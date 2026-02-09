# Step Functions Solution Architecture

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         AWS Cloud                               │
│                                                                 │
│  ┌────────────────┐                                            │
│  │  EventBridge   │  Schedule: Daily at 7 AM UTC              │
│  │   (Cron)       │                                            │
│  └────────┬───────┘                                            │
│           │                                                     │
│           │ Triggers                                           │
│           ▼                                                     │
│  ┌────────────────────────────────────────────────────────┐   │
│  │          AWS Step Functions State Machine              │   │
│  │              "npi-dentist-pipeline"                    │   │
│  │                                                        │   │
│  │  ┌──────────────────────────────────────────────┐    │   │
│  │  │ 1. Fetch Batch (Lambda Invoke)               │    │   │
│  │  └──────────────┬───────────────────────────────┘    │   │
│  │                 │                                      │   │
│  │                 ▼                                      │   │
│  │  ┌──────────────────────────────────────────────┐    │   │
│  │  │ 2. Check More Records? (Choice)              │    │   │
│  │  └──────┬───────────────────────────────┬───────┘    │   │
│  │         │ Yes                            │ No         │   │
│  │         ▼                                ▼            │   │
│  │  ┌──────────────┐              ┌─────────────────┐  │   │
│  │  │ 3. Prepare   │              │ 5. Complete     │  │   │
│  │  │  Next Batch  │              │    Success! 🎉  │  │   │
│  │  └──────┬───────┘              └─────────────────┘  │   │
│  │         │                                            │   │
│  │         ▼                                            │   │
│  │  ┌──────────────┐                                   │   │
│  │  │ 4. Wait 2s   │                                   │   │
│  │  └──────┬───────┘                                   │   │
│  │         │                                            │   │
│  │         └──────────────┐                            │   │
│  │                        │ Loop back                  │   │
│  │                        ▼                            │   │
│  │              (Back to step 1)                       │   │
│  └────────────────────────────────────────────────────┘   │
│                         │                                   │
│                         │ Invokes                           │
│                         ▼                                   │
│  ┌─────────────────────────────────────────────────────┐  │
│  │        AWS Lambda Function                          │  │
│  │        "npi-dentist-extractor"                      │  │
│  │                                                     │  │
│  │  Runtime: Python 3.11                              │  │
│  │  Memory: 512 MB                                    │  │
│  │  Timeout: 15 minutes                               │  │
│  │                                                     │  │
│  │  ┌─────────────────────────────────────┐          │  │
│  │  │  1. Fetch 5,000 dentist records     │          │  │
│  │  │     from NPI API (25 API calls)      │          │  │
│  │  │                                      │          │  │
│  │  │  2. Transform and validate data     │          │  │
│  │  │                                      │          │  │
│  │  │  3. Write to S3 as JSON file        │          │  │
│  │  │                                      │          │  │
│  │  │  4. Return status + next position   │          │  │
│  │  └─────────────────────────────────────┘          │  │
│  └─────────────────────┬───────────────────────────────┘  │
│                        │                                   │
│                        │ Writes data                       │
│                        ▼                                   │
│  ┌─────────────────────────────────────────────────────┐  │
│  │               Amazon S3 Bucket                      │  │
│  │                                                     │  │
│  │  your-bucket/raw/npi_dentists/                     │  │
│  │    └── execution_date=2026-02-08/                  │  │
│  │         ├── dentists_batch_0001.json (5,000 rec)   │  │
│  │         ├── dentists_batch_0002.json (5,000 rec)   │  │
│  │         ├── dentists_batch_0003.json (5,000 rec)   │  │
│  │         └── ... (40 files total)                   │  │
│  └─────────────────────────────────────────────────────┘  │
│                                                           │
│  ┌─────────────────────────────────────────────────────┐  │
│  │          CloudWatch Logs                            │  │
│  │  - Lambda execution logs                            │  │
│  │  - Step Functions execution history                 │  │
│  │  - API call details                                 │  │
│  └─────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘

External API:
┌─────────────────────────────────────┐
│  NPI Registry API                   │
│  https://npiregistry.cms.hhs.gov    │
│  - Returns 200 dentists per call    │
│  - Total: ~200,000 dentists         │
└─────────────────────────────────────┘
```

---

## Execution Flow

### Step-by-Step Process

```
┌─ START ──────────────────────────────────────────────────────┐
│                                                               │
│  Input: {                                                     │
│    "skip": 0,                                                 │
│    "batch_number": 1,                                         │
│    "bucket": "your-bucket",                                   │
│    "prefix": "raw/npi_dentists"                               │
│  }                                                            │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ BATCH 1 ─────────────────────────────────────────────────────┐
│  Lambda invoked with skip=0                                   │
│                                                               │
│  ┌─────────────────────────────────────────────────┐         │
│  │ API Call 1:  skip=0    → 200 records            │         │
│  │ API Call 2:  skip=200  → 200 records            │         │
│  │ API Call 3:  skip=400  → 200 records            │         │
│  │ ...                                              │         │
│  │ API Call 25: skip=4800 → 200 records            │         │
│  └─────────────────────────────────────────────────┘         │
│                                                               │
│  Total: 5,000 records fetched                                 │
│  Duration: ~10 minutes                                        │
│                                                               │
│  Output: {                                                    │
│    "statusCode": 200,                                         │
│    "batch_number": 1,                                         │
│    "records_in_batch": 5000,                                  │
│    "has_more": true,                                          │
│    "next_skip": 5000,                                         │
│    "s3_key": "...dentists_batch_0001.json"                    │
│  }                                                            │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ CHECK MORE RECORDS? ─────────────────────────────────────────┐
│  has_more = true? → YES                                       │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ PREPARE NEXT BATCH ──────────────────────────────────────────┐
│  skip = 5000                                                  │
│  batch_number = 2                                             │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ WAIT 2 SECONDS ──────────────────────────────────────────────┐
│  (Prevent API rate limiting)                                  │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ BATCH 2 ─────────────────────────────────────────────────────┐
│  Lambda invoked with skip=5000                                │
│  Fetches records 5001-10000                                   │
│  Writes to dentists_batch_0002.json                           │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
                    ... (Repeats 38 more times) ...
                                    │
                                    ▼
┌─ BATCH 40 ────────────────────────────────────────────────────┐
│  Lambda invoked with skip=195000                              │
│  Fetches last ~5000 records                                   │
│  Writes to dentists_batch_0040.json                           │
│                                                               │
│  Output: {                                                    │
│    "statusCode": 200,                                         │
│    "batch_number": 40,                                        │
│    "records_in_batch": 4723,                                  │
│    "has_more": false,    ← No more data!                      │
│    "next_skip": null                                          │
│  }                                                            │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ CHECK MORE RECORDS? ─────────────────────────────────────────┐
│  has_more = false? → NO                                       │
└───────────────────────────────────┬───────────────────────────┘
                                    │
                                    ▼
┌─ COMPLETE SUCCESS! ───────────────────────────────────────────┐
│  🎉 All dentist records extracted!                            │
│                                                               │
│  Total batches: 40                                            │
│  Total records: ~200,000                                      │
│  Total duration: ~6-8 hours                                   │
│  S3 location: s3://bucket/raw/npi_dentists/                   │
│                execution_date=2026-02-08/                     │
└─ END ────────────────────────────────────────────────────────┘
```

---

## Data Flow Diagram

```
┌──────────────────────────────────────────────────────────────┐
│                    NPI Registry API                          │
│            (External Data Source)                            │
└────────────────────┬─────────────────────────────────────────┘
                     │
                     │ HTTP GET requests
                     │ (200 records per call)
                     │
                     ▼
┌──────────────────────────────────────────────────────────────┐
│                  AWS Lambda Function                         │
│                                                              │
│  ┌────────────────────────────────────────────────────┐    │
│  │  Input Parameters:                                 │    │
│  │  - skip: Starting position (0, 5000, 10000...)     │    │
│  │  - batch_number: Batch counter (1, 2, 3...)       │    │
│  │  - bucket: S3 bucket name                          │    │
│  │  - prefix: S3 folder prefix                        │    │
│  └────────────────────────────────────────────────────┘    │
│                         │                                    │
│                         ▼                                    │
│  ┌────────────────────────────────────────────────────┐    │
│  │  Processing:                                       │    │
│  │  1. Make 25 API calls (skip, skip+200, ...)       │    │
│  │  2. Collect 5,000 dentist records                  │    │
│  │  3. Format as JSON                                 │    │
│  │  4. Calculate next_skip position                   │    │
│  │  5. Determine if more data exists                  │    │
│  └────────────────────────────────────────────────────┘    │
│                         │                                    │
│                         ▼                                    │
│  ┌────────────────────────────────────────────────────┐    │
│  │  Output:                                           │    │
│  │  - Records written to S3                           │    │
│  │  - Status information                              │    │
│  │  - Next batch parameters                           │    │
│  └────────────────────────────────────────────────────┘    │
└────────────────┬──────────────────────┬────────────────────┘
                 │                      │
                 │ Writes JSON          │ Returns status
                 ▼                      ▼
┌──────────────────────────┐  ┌────────────────────────────┐
│      Amazon S3           │  │   Step Functions           │
│                          │  │   State Machine            │
│  Stores JSON files:      │  │                            │
│  - batch_0001.json       │  │  Orchestrates:             │
│  - batch_0002.json       │  │  - Loop control            │
│  - batch_0003.json       │  │  - Error handling          │
│  - ...                   │  │  - Retry logic             │
└──────────────────────────┘  │  - Flow decisions          │
                              └────────────────────────────┘
```

---

## Component Details

### 1. EventBridge Schedule Rule

**Purpose**: Triggers the pipeline automatically on schedule

**Configuration**:
- Schedule: Cron expression `0 7 * * ? *` (7 AM UTC daily)
- Target: Step Functions state machine
- Input: Initial parameters (skip=0, batch_number=1)

**Cost**: Free (no charge for scheduling)

---

### 2. Step Functions State Machine

**Purpose**: Orchestrates the workflow, manages loops and error handling

**States**:
1. **FetchDentistsBatch** (Task)
   - Invokes Lambda function
   - Passes current position and batch number
   - Handles retries on Lambda failures

2. **CheckMoreRecords** (Choice)
   - Examines `has_more` flag
   - Routes to next batch or completion

3. **PrepareNextBatch** (Pass)
   - Increments batch number
   - Updates skip position
   - Prepares input for next iteration

4. **WaitBetweenBatches** (Wait)
   - 2-second pause
   - Prevents API rate limiting
   - Allows system to stabilize

5. **CompleteSuccess** (Pass)
   - Final state on completion
   - Returns summary information

**Error Handling**:
- Automatic retries (3 attempts)
- Exponential backoff (2x multiplier)
- Graceful failure with error details

**Cost**: $0.025 per 1,000 state transitions

---

### 3. Lambda Function

**Purpose**: Fetches data from API and writes to S3

**Specifications**:
- Runtime: Python 3.11
- Memory: 512 MB (configurable)
- Timeout: 900 seconds (15 minutes)
- Handler: `lambda_function.lambda_handler`

**Key Functions**:

1. **`requests_session()`**
   - Creates HTTP session with retry logic
   - Handles transient API failures
   - Implements exponential backoff

2. **`fetch_dentists_batch()`**
   - Makes multiple API calls (up to 25)
   - Collects records into batch
   - Monitors timeout (stops at 13 min)
   - Returns: (records, next_skip, has_more)

3. **`upload_to_s3()`**
   - Formats data as JSON
   - Writes to S3 with date partitioning
   - Returns S3 key for tracking

4. **`lambda_handler()`**
   - Main entry point
   - Coordinates fetching and uploading
   - Returns status to Step Functions

**Environment Variables**:
- `S3_BUCKET`: Target S3 bucket name
- `S3_PREFIX`: Folder prefix (default: raw/npi_dentists)

**IAM Permissions Required**:
- `s3:PutObject` - Write files to S3
- `s3:PutObjectAcl` - Set file permissions

**Cost**: $0.0000166667 per GB-second

---

### 4. S3 Bucket

**Purpose**: Stores extracted dentist data

**Structure**:
```
your-bucket/
└── raw/
    └── npi_dentists/
        └── execution_date=2026-02-08/
            ├── dentists_batch_0001.json
            ├── dentists_batch_0002.json
            ├── dentists_batch_0003.json
            └── ... (40 files total)
```

**Partitioning**:
- By execution date (YYYY-MM-DD)
- Enables easy querying with Athena/Glue
- Separates daily runs

**File Format**:
- JSON (human-readable, easy to process)
- ~5,000 records per file
- Total size: ~500 MB per execution

**Cost**: $0.023 per GB/month + $0.005 per 1,000 PUT requests

---

### 5. CloudWatch Logs

**Purpose**: Monitoring, debugging, auditing

**Log Groups**:
1. `/aws/lambda/npi-dentist-extractor`
   - Lambda execution logs
   - API call details
   - Error messages

2. `/aws/stepfunctions/npi-dentist-pipeline` (if enabled)
   - State machine execution history
   - State transitions
   - Input/output for each state

**Retention**: 7 days (configurable)

**Cost**: $0.50 per GB ingested

---

## Timing Diagram

```
Time    │ Activity
────────┼─────────────────────────────────────────────────────
0:00    │ EventBridge triggers Step Functions
0:01    │ Step Functions starts, invokes Lambda (Batch 1)
0:11    │ Batch 1 complete → 5,000 records written to S3
0:11    │ Check more records? → YES
0:11    │ Prepare next batch (skip=5000, batch=2)
0:13    │ Lambda invoked (Batch 2)
0:23    │ Batch 2 complete → 5,000 records written
0:23    │ Check more records? → YES
...     │ ... (repeats)
6:30    │ Lambda invoked (Batch 40)
6:40    │ Batch 40 complete → 4,723 records written
6:40    │ Check more records? → NO
6:41    │ Complete Success! 🎉
```

**Total Duration**: ~6-8 hours (depends on API response times)

---

## Error Handling Flow

```
┌─ Lambda Execution ────────────────────────────────────────────┐
│                                                               │
│  Normal execution → Success                                   │
│         │                                                     │
│         ▼                                                     │
│  ┌──────────────┐                                            │
│  │   Success    │ → Return to Step Functions                 │
│  └──────────────┘                                            │
│                                                               │
│  Error occurs → Retry Logic                                   │
│         │                                                     │
│         ▼                                                     │
│  ┌──────────────────────────────────────┐                    │
│  │ Attempt 1: Wait 2 seconds, retry     │                    │
│  ├──────────────────────────────────────┤                    │
│  │ Attempt 2: Wait 4 seconds, retry     │                    │
│  ├──────────────────────────────────────┤                    │
│  │ Attempt 3: Wait 8 seconds, retry     │                    │
│  └──────────────┬───────────────────────┘                    │
│                 │                                             │
│         ┌───────┴────────┐                                    │
│         │                │                                    │
│         ▼                ▼                                    │
│    Success           Failure                                  │
│         │                │                                    │
│         │                └──→ Step Functions catches error    │
│         │                     - Logs error details            │
│         │                     - Sends notification (optional) │
│         │                     - Execution fails gracefully    │
│         │                                                     │
│         └──→ Continue to next batch                           │
└───────────────────────────────────────────────────────────────┘
```

---

## Security Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      IAM Roles                              │
└─────────────────────────────────────────────────────────────┘

1. Lambda Execution Role
   ├─ Permissions:
   │  ├─ CloudWatch Logs: Write logs
   │  └─ S3: PutObject (write files)
   └─ Trust Policy: Lambda service can assume this role

2. Step Functions Execution Role
   ├─ Permissions:
   │  └─ Lambda: InvokeFunction
   └─ Trust Policy: Step Functions service can assume this role

3. EventBridge Role
   ├─ Permissions:
   │  └─ Step Functions: StartExecution
   └─ Trust Policy: EventBridge service can assume this role

┌─────────────────────────────────────────────────────────────┐
│                   Network Security                          │
└─────────────────────────────────────────────────────────────┘

- Lambda: No VPC needed (calls public NPI API)
- S3: Bucket policy restricts access to Lambda role
- Encryption: S3 SSE-S3 (default) or SSE-KMS (optional)
```

---

## Comparison: Step Functions vs Other Solutions

| Aspect | Step Functions | EC2 | Lambda Self-Invoke |
|--------|---------------|-----|-------------------|
| **Setup Complexity** | Medium | Low | Medium |
| **Monitoring** | Excellent (Visual) | Manual | CloudWatch only |
| **Error Handling** | Built-in | Manual | Manual |
| **Cost** | ~$6.50/month | ~$3-7/month | ~$1-3/month |
| **Scalability** | Auto | Manual | Auto |
| **Maintenance** | Low | Medium | Low |
| **Debugging** | Easy (visual) | SSH required | Logs only |
| **Timeout Limits** | None (orchestrated) | None | 15 min per invoke |
| **Best For** | Production, visibility | Simple, budget | Serverless purists |

---

## Summary

**Step Functions provides:**
- ✅ Visual workflow monitoring
- ✅ Built-in error handling and retries
- ✅ No timeout limits (orchestrated Lambda calls)
- ✅ Production-grade reliability
- ✅ Easy debugging and maintenance
- ✅ Scalable and fully managed

**Trade-offs:**
- Slightly more expensive than pure Lambda (~$6.50 vs $1-3/month)
- More initial setup than EC2
- Best value for production workloads needing visibility

**Perfect for:**
- Enterprise data pipelines
- Workflows requiring monitoring
- Teams needing operational visibility
- Production workloads with SLAs


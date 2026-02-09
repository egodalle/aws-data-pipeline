# Step Functions Quick Start Guide (15 Minutes)

## 🚀 Fast Track Implementation

Follow these steps to get your Step Functions pipeline running quickly.

---

## Step 1: Create Lambda Function (5 minutes)

### AWS Console:
1. **Lambda** → **Create function**
   - Name: `npi-dentist-extractor`
   - Runtime: Python 3.11
   - Create function

2. **Upload Code**
   - Upload from → .zip file
   - Select: `/Users/edgodalle/AWS Data Pipeline/lambda_stepfunctions.zip`
   - Save

3. **Configuration** → **General configuration** → Edit
   - Memory: 512 MB
   - Timeout: 900 seconds (15 min)
   - Save

4. **Configuration** → **Environment variables** → Edit
   - Add: `S3_BUCKET` = `your-bucket-name`
   - Add: `S3_PREFIX` = `raw/npi_dentists`
   - Save

5. **Configuration** → **Permissions** → Click role name
   - Add permissions → Create inline policy
   - JSON tab → Paste:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["s3:PutObject", "s3:PutObjectAcl"],
    "Resource": "arn:aws:s3:::your-bucket-name/*"
  }]
}
```
   - Name: `s3-write-access` → Create policy

---

## Step 2: Test Lambda (2 minutes)

1. **Test** tab → **Test event**:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

2. Click **Test** → Wait 10 min → Should succeed ✅

---

## Step 3: Create Step Functions (5 minutes)

### AWS Console:
1. **Step Functions** → **Create state machine**
   - Type: Standard
   - Choose: Write your workflow in code

2. **Paste this definition**:

```json
{
  "Comment": "NPI Dentist Data Pipeline",
  "StartAt": "FetchDentistsBatch",
  "States": {
    "FetchDentistsBatch": {
      "Type": "Task",
      "Resource": "arn:aws:states:::lambda:invoke",
      "Parameters": {
        "FunctionName": "npi-dentist-extractor",
        "Payload": {
          "skip.$": "$.skip",
          "batch_number.$": "$.batch_number",
          "bucket.$": "$.bucket",
          "prefix.$": "$.prefix"
        }
      },
      "ResultSelector": {
        "statusCode.$": "$.Payload.statusCode",
        "message.$": "$.Payload.message",
        "batch_number.$": "$.Payload.batch_number",
        "records_in_batch.$": "$.Payload.records_in_batch",
        "next_skip.$": "$.Payload.next_skip",
        "has_more.$": "$.Payload.has_more",
        "s3_key.$": "$.Payload.s3_key"
      },
      "ResultPath": "$.result",
      "Retry": [{
        "ErrorEquals": ["Lambda.ServiceException", "Lambda.AWSLambdaException"],
        "IntervalSeconds": 2,
        "MaxAttempts": 3,
        "BackoffRate": 2
      }],
      "Next": "CheckMoreRecords"
    },
    "CheckMoreRecords": {
      "Type": "Choice",
      "Choices": [{
        "Variable": "$.result.has_more",
        "BooleanEquals": true,
        "Next": "PrepareNextBatch"
      }],
      "Default": "CompleteSuccess"
    },
    "PrepareNextBatch": {
      "Type": "Pass",
      "Parameters": {
        "skip.$": "$.result.next_skip",
        "batch_number.$": "States.MathAdd($.batch_number, 1)",
        "bucket.$": "$.bucket",
        "prefix.$": "$.prefix"
      },
      "Next": "WaitBetweenBatches"
    },
    "WaitBetweenBatches": {
      "Type": "Wait",
      "Seconds": 2,
      "Next": "FetchDentistsBatch"
    },
    "CompleteSuccess": {
      "Type": "Pass",
      "Parameters": {
        "status": "SUCCESS",
        "total_batches.$": "$.batch_number"
      },
      "End": true
    }
  }
}
```

3. **Configure**:
   - Name: `npi-dentist-pipeline`
   - Execution role: Create new role
   - Logging: ALL (recommended)
   - Create state machine

---

## Step 4: Test Step Functions (2 minutes)

1. **Start execution**
2. **Input**:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

3. Click **Start execution**
4. Watch the visual graph - steps turn green as they complete ✅

---

## Step 5: Schedule Daily Runs (3 minutes)

### AWS Console:
1. **EventBridge** → **Rules** → **Create rule**
   - Name: `npi-daily-extraction`
   - Event bus: default
   - Next

2. **Schedule**:
   - Type: Schedule
   - Cron: `0 7 * * ? *` (daily 7 AM UTC)
   - Next

3. **Target**:
   - Target: Step Functions state machine
   - State machine: `npi-dentist-pipeline`
   - Input: Constant JSON:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

   - Create new role
   - Next → Create rule

---

## ✅ Done!

Your pipeline will now run daily at 7 AM UTC (2 AM EST).

### Monitor Progress:
- **Step Functions** → `npi-dentist-pipeline` → Executions
- **CloudWatch** → Log Groups → `/aws/lambda/npi-dentist-extractor`
- **S3** → Your bucket → `raw/npi_dentists/`

### Verify Data:
```bash
aws s3 ls s3://your-bucket-name/raw/npi_dentists/
```

---

## Quick Commands

```bash
# Check Lambda status
aws lambda get-function --function-name npi-dentist-extractor

# List Step Functions executions
aws stepfunctions list-executions \
  --state-machine-arn arn:aws:states:REGION:ACCOUNT:stateMachine:npi-dentist-pipeline \
  --max-results 5

# View Lambda logs
aws logs tail /aws/lambda/npi-dentist-extractor --follow

# Check S3 data
aws s3 ls s3://your-bucket-name/raw/npi_dentists/ --recursive --human-readable
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Lambda timeout | Reduce `BATCH_SIZE` to 3000 in code |
| Permission denied | Check IAM roles for S3 write access |
| Can't find data | Verify bucket name in environment variables |
| Step Functions fails | Check Lambda role has permissions |

---

## Cost: ~$6.50/month

- Lambda: $6.00
- Step Functions: $0.15
- S3: $0.35

**Per run: ~$0.22**

---

## Need detailed help?

📖 See: `STEPFUNCTIONS_DETAILED_GUIDE.md` for complete instructions

🎉 **You're all set!**


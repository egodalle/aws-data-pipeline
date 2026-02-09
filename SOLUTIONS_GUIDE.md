# NPI Dentist Pipeline - Timeout Solutions

## 🚨 Problem
Your current `lambda_function.py` times out because it tries to fetch **ALL dentists** (200,000+) in a single Lambda execution, which takes >15 minutes (Lambda's max timeout).

## 📊 Solutions Comparison

| Solution | Cost/Month | Complexity | Best For |
|----------|-----------|------------|----------|
| **EC2/ECS** | $3-7 | Low | Long-running jobs |
| **Lambda + Self-Invoke** | $1-3 | Medium | Serverless, simple |
| **Step Functions** | $2-5 | High | Enterprise, monitoring |
| **Lambda (Limited Data)** | <$1 | Low | Small datasets only |

---

## ✅ RECOMMENDED: Option 1 - EC2/ECS/Fargate

### Why This is Best
- ✅ No 15-minute limit
- ✅ Same code (minimal changes)
- ✅ Cheaper for long-running jobs ($3-7/month)
- ✅ Simple to implement
- ✅ Run on schedule with EventBridge

### Implementation

#### A. Using EC2 (Simplest)

**1. Launch EC2 Instance**
```bash
# Use t3.small with Amazon Linux 2023
# Estimated cost: ~$7/month on-demand, ~$3/month spot
```

**2. Setup Script**
```bash
# SSH into EC2
ssh -i your-key.pem ec2-user@your-instance

# Install dependencies
sudo yum update -y
sudo yum install -y python3 pip
pip3 install boto3 requests

# Copy your script
scp -i your-key.pem ec2_script.py ec2-user@your-instance:~/

# Set environment variables
export S3_BUCKET="your-bucket-name"
export S3_PREFIX="raw/npi_dentists"

# Run it
python3 ec2_script.py
```

**3. Schedule with Cron**
```bash
# Edit crontab
crontab -e

# Run daily at 2 AM
0 2 * * * cd /home/ec2-user && /usr/bin/python3 ec2_script.py >> /var/log/npi_pipeline.log 2>&1
```

#### B. Using ECS Fargate (Recommended for Production)

**1. Create Dockerfile**
```dockerfile
FROM python:3.11-slim

WORKDIR /app
COPY ec2_script.py .
COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

CMD ["python", "ec2_script.py"]
```

**2. Deploy to ECR and ECS**
```bash
# Build and push
docker build -t npi-pipeline .
aws ecr create-repository --repository-name npi-pipeline
docker tag npi-pipeline:latest YOUR_ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/npi-pipeline:latest
docker push YOUR_ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/npi-pipeline:latest

# Create ECS task definition (see AWS Console)
# Schedule with EventBridge to run ECS task daily
```

**Cost:** ~$2-4/month (only runs when scheduled)

---

## Option 2: Lambda with Self-Invocation (Serverless)

### How It Works
1. Lambda processes 5,000 records (~10 minutes)
2. Saves data to S3
3. Invokes itself for the next batch
4. Repeats until all data is processed

### Files
- **`lambda_function_paginated.py`** - Modified Lambda function

### Setup

**1. Deploy Lambda**
```bash
# Package dependencies
pip install requests -t package/
cp lambda_function_paginated.py package/
cd package && zip -r ../lambda_function.zip . && cd ..

# Upload to Lambda (or use AWS Console)
aws lambda update-function-code \
  --function-name your-function-name \
  --zip-file fileb://lambda_function.zip
```

**2. Update Lambda Settings**
- **Timeout:** 15 minutes (900 seconds)
- **Memory:** 512 MB
- **Environment Variables:**
  - `S3_BUCKET`: your-bucket-name
  - `S3_PREFIX`: raw/npi_dentists
- **Permissions:** Add Lambda invoke permission (for self-invocation)

**3. Add IAM Permissions**
```json
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:REGION:ACCOUNT:function:YOUR_FUNCTION_NAME"
}
```

**4. Trigger First Invocation**
```json
{
  "skip": 0,
  "batch_number": 1
}
```

### Pros
- ✅ Fully serverless
- ✅ No server management
- ✅ Auto-scales

### Cons
- ❌ More complex
- ❌ Harder to monitor (multiple invocations)
- ❌ Need CloudWatch to track progress

**Cost:** ~$1-3/month

---

## Option 3: AWS Step Functions (Enterprise Grade)

### How It Works
1. Step Functions orchestrates multiple Lambda invocations
2. Built-in error handling and retry logic
3. Visual workflow monitoring
4. State management handled by AWS

### Files
- **`lambda_function_paginated.py`** - Lambda function (same as Option 2)
- **`step_functions_definition.json`** - Step Functions state machine

### Setup

**1. Deploy Lambda** (same as Option 2)

**2. Create Step Functions State Machine**
```bash
# In AWS Console > Step Functions > Create state machine
# Choose "Write your workflow in code"
# Paste contents of step_functions_definition.json
# Replace YOUR_LAMBDA_FUNCTION_NAME with your Lambda ARN
```

**3. Start Execution**
```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

### Pros
- ✅ Best monitoring and visibility
- ✅ Built-in error handling
- ✅ Easy to pause/resume
- ✅ Visual workflow
- ✅ Production-grade

### Cons
- ❌ More complex setup
- ❌ Step Functions cost ($0.025 per 1,000 state transitions)

**Cost:** ~$2-5/month (Lambda + Step Functions)

---

## Option 4: Limit Data in Lambda (Quick Fix)

If you only need **recent or partial data**, modify the original Lambda to fetch less:

### Modify Original Lambda
```python
# In fetch_all_dentists(), add a max limit:
MAX_RECORDS = 5000  # Fetch only 5,000 records

while True:
    if len(all_results) >= MAX_RECORDS:
        print(f"Reached max records limit: {MAX_RECORDS}")
        break
    # ... rest of code
```

### Pros
- ✅ Simplest fix
- ✅ Works within Lambda limits

### Cons
- ❌ Incomplete data
- ❌ Not suitable if you need all records

---

## 🎯 My Recommendation

### For Your Use Case (NPI Data Pipeline)

**1st Choice: EC2 with Spot Instance** 💰
- Cost: ~$3/month
- Simple to implement
- No time limits
- Schedule with cron or EventBridge

**2nd Choice: ECS Fargate** 🚀
- Cost: ~$2-4/month
- Containerized (portable)
- No server management
- Easy to schedule

**3rd Choice: Lambda Self-Invocation** ⚡
- Cost: ~$1-3/month
- Fully serverless
- Good for learning serverless patterns

### Quick Decision Tree

```
Need ALL dentist data?
├─ YES → Need enterprise monitoring?
│  ├─ YES → Step Functions
│  └─ NO  → EC2/ECS (simplest)
└─ NO  → How often do you run this?
   ├─ Daily/Weekly → Lambda with limit
   └─ One-time → EC2 spot instance
```

---

## 📦 Files Created

1. **`lambda_function_paginated.py`** - Lambda with self-invocation
2. **`step_functions_definition.json`** - Step Functions workflow
3. **`ec2_script.py`** - EC2/ECS/Fargate compatible script
4. **`SOLUTIONS_GUIDE.md`** - This guide

---

## 🚀 Next Steps

### To Implement EC2 Solution (Recommended)
1. Use `ec2_script.py` (same code as your Lambda)
2. Launch t3.small spot instance
3. Install Python and dependencies
4. Set environment variables
5. Run manually or schedule with cron

### To Implement Lambda Solution
1. Use `lambda_function_paginated.py`
2. Update Lambda timeout to 15 minutes
3. Add Lambda invoke permissions
4. Test with manual trigger

### To Implement Step Functions
1. Deploy `lambda_function_paginated.py`
2. Create Step Functions state machine from `step_functions_definition.json`
3. Update Lambda ARN in state machine
4. Execute state machine

---

## 📧 Support

If you need help implementing any solution, let me know:
- Actual NPI data volume needed
- How often you run this pipeline
- Your preference (serverless vs. EC2)

I can provide exact deployment commands!


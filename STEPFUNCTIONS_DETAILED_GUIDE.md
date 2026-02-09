# AWS Step Functions Solution - Complete Implementation Guide

## 📋 Table of Contents
1. [Prerequisites](#prerequisites)
2. [Step 1: Create and Deploy Lambda Function](#step-1-create-and-deploy-lambda-function)
3. [Step 2: Configure Lambda Settings](#step-2-configure-lambda-settings)
4. [Step 3: Create Step Functions State Machine](#step-3-create-step-functions-state-machine)
5. [Step 4: Test the Workflow](#step-4-test-the-workflow)
6. [Step 5: Schedule with EventBridge](#step-5-schedule-with-eventbridge)
7. [Monitoring and Troubleshooting](#monitoring-and-troubleshooting)
8. [Cost Breakdown](#cost-breakdown)

---

## Prerequisites

### What You Need
- ✅ AWS Account with appropriate permissions
- ✅ AWS CLI installed and configured (optional but helpful)
- ✅ S3 bucket created for storing data
- ✅ Lambda deployment package ready (`lambda_stepfunctions.zip` - already created!)

### Required IAM Permissions
You'll need permissions to:
- Create and manage Lambda functions
- Create and manage Step Functions state machines
- Create EventBridge rules
- Create IAM roles and policies

---

## Step 1: Create and Deploy Lambda Function

### 1.1 Create Lambda Function in AWS Console

1. **Navigate to Lambda Console**
   - Go to AWS Console → Services → Lambda
   - Click **"Create function"**

2. **Configure Basic Settings**
   - **Function name**: `npi-dentist-extractor`
   - **Runtime**: Python 3.11 or Python 3.12
   - **Architecture**: x86_64 (default)
   - **Execution role**: 
     - Select **"Create a new role with basic Lambda permissions"**
     - Role name will be auto-generated (e.g., `npi-dentist-extractor-role-xyz`)

3. **Click "Create function"**

### 1.2 Upload Lambda Deployment Package

**Option A: Using AWS Console (Easiest)**

1. In your Lambda function page, scroll to **"Code source"** section
2. Click **"Upload from"** dropdown → Select **".zip file"**
3. Click **"Upload"** button
4. Navigate to `/Users/edgodalle/AWS Data Pipeline/` and select `lambda_stepfunctions.zip`
5. Click **"Save"**
6. Wait for upload to complete (may take 1-2 minutes)

**Option B: Using AWS CLI**

```bash
# Navigate to your project directory
cd "/Users/edgodalle/AWS Data Pipeline"

# Update Lambda function code
aws lambda update-function-code \
  --function-name npi-dentist-extractor \
  --zip-file fileb://lambda_stepfunctions.zip \
  --region us-east-1

# Wait for update to complete
aws lambda wait function-updated \
  --function-name npi-dentist-extractor \
  --region us-east-1
```

### 1.3 Verify Upload

1. In the Lambda console, check the **"Code source"** section
2. You should see `lambda_function.py` and various dependency folders
3. Click on `lambda_function.py` to verify the code is there

---

## Step 2: Configure Lambda Settings

### 2.1 Update Function Configuration

1. **Navigate to Configuration Tab**
   - In your Lambda function, click the **"Configuration"** tab
   - Select **"General configuration"** from the left menu

2. **Edit Settings**
   - Click **"Edit"** button
   - **Memory**: 512 MB
   - **Timeout**: 15 minutes (900 seconds)
   - **Description**: "NPI Dentist data extraction - Step Functions batch processor"
   - Click **"Save"**

### 2.2 Add Environment Variables

1. **Navigate to Environment Variables**
   - Still in Configuration tab
   - Select **"Environment variables"** from left menu
   - Click **"Edit"**

2. **Add Variables**
   - Click **"Add environment variable"**
   - **Key**: `S3_BUCKET`
   - **Value**: `your-bucket-name` (replace with your actual bucket name)
   
   - Click **"Add environment variable"** again
   - **Key**: `S3_PREFIX`
   - **Value**: `raw/npi_dentists`
   
   - Click **"Save"**

### 2.3 Update IAM Permissions

1. **Navigate to Permissions**
   - In Configuration tab, select **"Permissions"** from left menu
   - Click on the **Execution role name** (opens in new tab)

2. **Add S3 Write Permissions**
   - In IAM console, click **"Add permissions"** → **"Create inline policy"**
   - Click **"JSON"** tab
   - Paste this policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "S3WriteAccess",
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::YOUR-BUCKET-NAME/*"
    }
  ]
}
```

   - **Replace** `YOUR-BUCKET-NAME` with your actual bucket name
   - Click **"Review policy"**
   - **Policy name**: `npi-s3-write-access`
   - Click **"Create policy"**

### 2.4 Test Lambda Function (Optional but Recommended)

1. **Go back to Lambda Console** → Your function → **Test** tab
2. **Create test event**:
   - **Event name**: `test-batch-1`
   - **Event JSON**:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

3. Click **"Save"**
4. Click **"Test"** button
5. **Expected result**: 
   - Execution duration: 8-12 minutes
   - Status: Success
   - Response should show:
     ```json
     {
       "statusCode": 200,
       "message": "Batch 1 completed successfully",
       "batch_number": 1,
       "records_in_batch": 5000,
       "has_more": true,
       "next_skip": 5000
     }
     ```

6. **Verify S3**:
   ```bash
   aws s3 ls s3://your-bucket-name/raw/npi_dentists/
   ```
   You should see a new folder: `execution_date=YYYY-MM-DD/`

---

## Step 3: Create Step Functions State Machine

### 3.1 Navigate to Step Functions Console

1. Go to AWS Console → Services → **Step Functions**
2. Click **"Create state machine"**

### 3.2 Choose Authoring Method

1. Select **"Write your workflow in code"**
2. **Type**: Standard (not Express)

### 3.3 Define State Machine

1. In the **Definition** section, paste this JSON:

```json
{
  "Comment": "NPI Dentist Data Pipeline - Paginated Processing with Step Functions",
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
      "Retry": [
        {
          "ErrorEquals": [
            "Lambda.ServiceException",
            "Lambda.AWSLambdaException",
            "Lambda.SdkClientException",
            "Lambda.TooManyRequestsException"
          ],
          "IntervalSeconds": 2,
          "MaxAttempts": 3,
          "BackoffRate": 2
        }
      ],
      "Catch": [
        {
          "ErrorEquals": ["States.ALL"],
          "Next": "HandleError",
          "ResultPath": "$.error"
        }
      ],
      "Next": "CheckMoreRecords"
    },
    "CheckMoreRecords": {
      "Type": "Choice",
      "Choices": [
        {
          "Variable": "$.result.has_more",
          "BooleanEquals": true,
          "Next": "PrepareNextBatch"
        }
      ],
      "Default": "CompleteSuccess"
    },
    "PrepareNextBatch": {
      "Type": "Pass",
      "Comment": "Prepare input for next batch",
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
      "Comment": "Brief pause between batches to avoid API rate limiting",
      "Next": "FetchDentistsBatch"
    },
    "CompleteSuccess": {
      "Type": "Pass",
      "Comment": "Pipeline completed successfully",
      "Parameters": {
        "status": "SUCCESS",
        "message": "All dentist records have been extracted successfully",
        "total_batches.$": "$.batch_number",
        "final_s3_location.$": "States.Format('s3://{}/{}/', $.bucket, $.prefix)"
      },
      "End": true
    },
    "HandleError": {
      "Type": "Pass",
      "Comment": "Error handler - log details",
      "Parameters": {
        "status": "FAILED",
        "error_info.$": "$.error",
        "last_successful_batch.$": "$.batch_number"
      },
      "Next": "FailState"
    },
    "FailState": {
      "Type": "Fail",
      "Error": "PipelineExecutionFailed",
      "Cause": "The NPI dentist extraction pipeline encountered an error"
    }
  }
}
```

2. **IMPORTANT**: If your Lambda function has a different name, replace `"FunctionName": "npi-dentist-extractor"` with your actual function name

3. You should see a **visual workflow** appear on the right side showing the flow

### 3.4 Configure State Machine

1. **State machine name**: `npi-dentist-pipeline`
2. **Execution role**: 
   - Select **"Create new role"**
   - The role will be automatically created with necessary permissions

3. **Logging** (Optional but recommended):
   - Expand **"Logging"** section
   - **Log level**: ALL
   - This helps with debugging

4. **Tracing** (Optional):
   - Enable **AWS X-Ray tracing** for detailed monitoring

### 3.5 Review and Create

1. Scroll down and click **"Create state machine"**
2. Wait for creation to complete
3. You'll be redirected to the state machine details page

---

## Step 4: Test the Workflow

### 4.1 Start Test Execution

1. On the state machine page, click **"Start execution"**

2. **Enter input JSON**:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

3. **Replace** `your-bucket-name` with your actual S3 bucket

4. **Execution name**: Leave default or enter: `test-run-1`

5. Click **"Start execution"**

### 4.2 Monitor Execution

You'll see a **visual representation** of the workflow:

1. **Graph View** (default):
   - Shows each step in the workflow
   - Steps turn green as they complete
   - Current step is highlighted in blue
   - Failed steps turn red

2. **Events Tab**:
   - Shows detailed execution history
   - Click on any event to see input/output JSON

3. **Execution Timeline**:
   - Shows how long each step took

### 4.3 What to Expect

**For a full run:**
- Each batch takes ~10-12 minutes
- Total dentists: ~200,000
- Batches needed: ~40 batches (5,000 each)
- **Total time**: ~6-8 hours

**Real-time progress:**
```
Batch 1: 0-5,000 ✅ (10 min)
Batch 2: 5,001-10,000 ✅ (10 min)
Batch 3: 10,001-15,000 ✅ (10 min)
...
Batch 40: 195,001-200,000 ✅ (10 min)
Complete! 🎉
```

### 4.4 Verify Data in S3

```bash
# List execution dates
aws s3 ls s3://your-bucket-name/raw/npi_dentists/

# List batch files for today
aws s3 ls s3://your-bucket-name/raw/npi_dentists/execution_date=2026-02-08/

# Download a sample file to verify
aws s3 cp s3://your-bucket-name/raw/npi_dentists/execution_date=2026-02-08/dentists_batch_0001.json ./sample.json

# Check the file
cat sample.json | head -50
```

### 4.5 Stop Execution (If Needed)

If you need to stop the execution:
1. Click **"Stop execution"** button
2. Select reason (Abort or Timeout)
3. Execution will stop gracefully
4. Already processed data remains in S3

---

## Step 5: Schedule with EventBridge

### 5.1 Create EventBridge Rule

1. Go to AWS Console → **Amazon EventBridge**
2. Click **"Rules"** in left menu
3. Click **"Create rule"**

### 5.2 Configure Rule

1. **Name**: `npi-dentist-daily-extraction`
2. **Description**: `Triggers NPI dentist data extraction daily at 2 AM EST`
3. **Event bus**: default
4. Click **"Next"**

### 5.3 Define Schedule

1. **Rule type**: Schedule
2. **Schedule pattern**: 
   - Choose **"A schedule that runs at a regular rate, such as every 10 minutes"**
   - OR choose **"A fine-grained schedule that runs at a specific time"**

**Option A: Cron Expression (Recommended)**
- Select **"A fine-grained schedule"**
- **Cron expression**: `0 7 * * ? *`
  - This runs daily at 7:00 AM UTC (2:00 AM EST)
  - Adjust as needed for your timezone

**Option B: Rate Expression**
- Select **"A schedule that runs at a regular rate"**
- Rate: `1 day`

3. **Flexible time window**: Off (for consistent timing)
4. Click **"Next"**

### 5.4 Select Target

1. **Target types**: AWS service
2. **Select a target**: Step Functions state machine
3. **State machine**: Select `npi-dentist-pipeline`

4. **Execution input**: 
   - Select **"Constant (JSON text)"**
   - Paste this JSON:

```json
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}
```

5. **Execution role**:
   - Select **"Create a new role for this specific resource"**
   - EventBridge will create the role automatically

6. Click **"Next"**

### 5.5 Configure Tags (Optional)

Add tags if needed:
- Key: `Project`, Value: `NPI-Data-Pipeline`
- Key: `Environment`, Value: `Production`

Click **"Next"**

### 5.6 Review and Create

1. Review all settings
2. Click **"Create rule"**
3. Rule is now active! ✅

### 5.7 Test the Schedule (Optional)

To test immediately without waiting:

1. Go to EventBridge → Rules
2. Select your rule: `npi-dentist-daily-extraction`
3. Click **"Actions"** → **"Invoke"**
4. This triggers it immediately
5. Go to Step Functions console to monitor execution

---

## Monitoring and Troubleshooting

### CloudWatch Logs

**Lambda Logs:**
```bash
# View Lambda logs
aws logs tail /aws/lambda/npi-dentist-extractor --follow

# Or in AWS Console:
# CloudWatch → Log Groups → /aws/lambda/npi-dentist-extractor
```

**Step Functions Logs:**
- Go to Step Functions → Your state machine → Logging
- View execution history and details

### Common Issues and Solutions

#### Issue 1: Lambda Timeout

**Symptoms**: Lambda times out before completing batch

**Solution**:
```python
# Reduce BATCH_SIZE in lambda_function.py
BATCH_SIZE = 3000  # Instead of 5000
```

Redeploy Lambda and test

#### Issue 2: Permission Denied - S3

**Symptoms**: Error writing to S3

**Solution**:
1. Check Lambda IAM role has S3 write permissions
2. Verify S3 bucket name is correct
3. Check bucket policy allows Lambda role

```bash
# Test S3 access from Lambda
aws lambda invoke \
  --function-name npi-dentist-extractor \
  --payload '{"skip":0,"batch_number":1,"bucket":"your-bucket","prefix":"test"}' \
  response.json
```

#### Issue 3: Step Functions Can't Invoke Lambda

**Symptoms**: Step Functions execution fails immediately

**Solution**:
1. Check Step Functions IAM role
2. Should have `lambda:InvokeFunction` permission
3. Update role policy:

```json
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:us-east-1:YOUR-ACCOUNT:function:npi-dentist-extractor"
}
```

#### Issue 4: API Rate Limiting

**Symptoms**: Frequent API errors in logs

**Solution**:
```python
# In lambda_function.py, increase backoff
def requests_session(retries=MAX_RETRIES, backoff=2):  # Changed from 1 to 2
```

Or add more delay between batches in Step Functions:
```json
"WaitBetweenBatches": {
  "Type": "Wait",
  "Seconds": 5,  # Changed from 2 to 5
  ...
}
```

#### Issue 5: Execution Takes Too Long

**Symptoms**: Execution runs for 10+ hours

**Expected**: This is normal! With 200,000 records:
- 40 batches × 10 minutes each = ~6-8 hours
- This is cheaper than keeping EC2 running 24/7

**To speed up**:
1. Increase Lambda memory to 1024 MB (makes it faster)
2. Increase BATCH_SIZE to 7500 (fewer Lambda invocations)

### Cost Monitoring

Set up billing alerts:

1. **CloudWatch Billing Alarms**:
   ```bash
   aws cloudwatch put-metric-alarm \
     --alarm-name npi-pipeline-cost-alert \
     --alarm-description "Alert when NPI pipeline costs exceed $10" \
     --metric-name EstimatedCharges \
     --namespace AWS/Billing \
     --statistic Maximum \
     --period 21600 \
     --evaluation-periods 1 \
     --threshold 10 \
     --comparison-operator GreaterThanThreshold
   ```

2. **Monitor in Cost Explorer**:
   - AWS Console → Cost Management → Cost Explorer
   - Filter by service: Lambda, Step Functions, S3

---

## Cost Breakdown

### Monthly Cost Estimate (Running Daily)

**Lambda Costs:**
- Invocations: 40 batches × 30 days = 1,200 invocations/month
- Duration: 10 min × 40 batches × 30 days = 12,000 minutes/month
- Memory: 512 MB = 0.5 GB
- GB-seconds: 12,000 min × 60 sec × 0.5 GB = 360,000 GB-seconds
- Cost: 360,000 × $0.0000166667 = **$6.00/month**
- Requests: 1,200 × $0.20/1M = **$0.0002/month**

**Step Functions Costs:**
- State transitions: ~5 per batch = 5 × 40 × 30 = 6,000 transitions/month
- Cost: 6,000 × $0.025/1,000 = **$0.15/month**

**S3 Costs:**
- Storage: ~500 MB/day = 15 GB/month
- Cost: 15 GB × $0.023 = **$0.35/month**
- PUT requests: 40 × 30 = 1,200/month
- Cost: 1,200 × $0.005/1,000 = **$0.006/month**

**Total: ~$6.50/month** 🎉

### One-Time Test Run

- Lambda: $0.20
- Step Functions: $0.005
- S3: $0.012
**Total: ~$0.22 per run**

---

## Advanced Configuration

### Optimize for Speed

**1. Increase Lambda Memory**
```bash
aws lambda update-function-configuration \
  --function-name npi-dentist-extractor \
  --memory-size 1024
```
- Faster processing = shorter runtime
- Costs more per second, but fewer seconds needed
- Usually balances out

**2. Parallel Processing (Advanced)**

Modify Step Functions to process multiple batches in parallel:
- Use `Map` state to process 5 batches simultaneously
- Reduces total time from 6 hours to ~2 hours
- Slightly higher cost but much faster

### Add Notifications

**1. SNS Notifications on Completion**

Add to Step Functions after `CompleteSuccess`:
```json
{
  "Type": "Task",
  "Resource": "arn:aws:states:::sns:publish",
  "Parameters": {
    "TopicArn": "arn:aws:sns:us-east-1:ACCOUNT:npi-pipeline-notifications",
    "Message": "NPI dentist extraction completed successfully!",
    "Subject": "NPI Pipeline - Success"
  },
  "End": true
}
```

**2. Email on Failure**

Add SNS publish in `HandleError` state

### Data Quality Checks

Add a validation Lambda after extraction:
1. Count total records
2. Check for duplicates
3. Validate data schema
4. Send report via SNS/email

---

## Summary Checklist

✅ **Lambda Function**
- [ ] Created function: `npi-dentist-extractor`
- [ ] Uploaded code package
- [ ] Set timeout: 900 seconds (15 min)
- [ ] Set memory: 512 MB
- [ ] Added environment variables
- [ ] Added S3 write permissions
- [ ] Tested successfully

✅ **Step Functions**
- [ ] Created state machine: `npi-dentist-pipeline`
- [ ] Pasted correct definition JSON
- [ ] Enabled logging
- [ ] Tested execution
- [ ] Verified data in S3

✅ **EventBridge Scheduling**
- [ ] Created rule for daily execution
- [ ] Set correct cron schedule
- [ ] Configured with correct input JSON
- [ ] Tested trigger

✅ **Monitoring**
- [ ] CloudWatch logs accessible
- [ ] Cost alerts configured
- [ ] Notifications set up (optional)

---

## Next Steps

1. ✅ **Run a full test** - Let it complete all batches
2. ✅ **Verify S3 data** - Check all batch files are there
3. ✅ **Set up downstream processing** - Transform data for analysis
4. ✅ **Document** - Note any adjustments you made
5. ✅ **Monitor costs** - Track spending in Cost Explorer

---

## Need Help?

Common commands for troubleshooting:

```bash
# Check Lambda function details
aws lambda get-function --function-name npi-dentist-extractor

# List recent executions
aws stepfunctions list-executions \
  --state-machine-arn arn:aws:states:REGION:ACCOUNT:stateMachine:npi-dentist-pipeline

# Get execution details
aws stepfunctions describe-execution \
  --execution-arn <execution-arn>

# Check S3 data
aws s3 ls s3://your-bucket/raw/npi_dentists/ --recursive --human-readable

# View Lambda logs
aws logs tail /aws/lambda/npi-dentist-extractor --follow --since 1h
```

**🎉 Congratulations!** You now have a production-grade, serverless data pipeline using AWS Step Functions!


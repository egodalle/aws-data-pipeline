# 🤖 Step Functions Deployment Guide

## Overview

This guide will help you deploy AWS Step Functions to automate the NPI dentist data extraction pipeline.

**What Step Functions Does:**
- 🔄 Orchestrates multiple Lambda batches automatically
- 🎯 Extracts ALL dentist data (~1.5 million records)
- ⏱️ Manages timing and error handling
- 📊 Provides visual monitoring of progress
- 🔁 Can be scheduled to run weekly/monthly

---

## 📋 Prerequisites

✅ Lambda function `npi-dentist-extractor` is deployed and tested  
✅ S3 bronze bucket is ready (`npi-datalake-bronze-826997462520`)  
✅ You've tested at least 1-2 batches manually

---

## 🚀 Deployment Steps

### **Step 1: Deploy Step Functions with Terraform**

```bash
cd "/Users/edgodalle/AWS Data Pipeline/terraform"

# Format Terraform files
terraform fmt

# Plan the Step Functions deployment
terraform plan -out=stepfunctions.tfplan

# Review the plan - you should see:
# - aws_iam_role.step_functions_role (to be created)
# - aws_sfn_state_machine.npi_extraction_pipeline (to be created)
# - aws_cloudwatch_event_rule.weekly_extraction (to be created)
# - And related resources

# Apply the changes
terraform apply stepfunctions.tfplan
```

### **Step 2: Verify Deployment**

```bash
# Get the Step Functions outputs
terraform output step_functions_name
terraform output step_functions_console_url

# Check the state machine exists
aws stepfunctions describe-state-machine \
  --state-machine-arn $(terraform output -raw step_functions_arn) \
  --region ap-southeast-1
```

---

## 🧪 Testing Step Functions

### **Option 1: Test via AWS Console (Recommended)**

1. **Open Step Functions Console:**
   ```bash
   # Get the console URL
   terraform output step_functions_console_url
   ```
   Or go to: https://console.aws.amazon.com/states/home?region=ap-southeast-1

2. **Start Execution:**
   - Click on `npi-datalake-extraction-pipeline`
   - Click **"Start execution"**
   - Use this input:
   ```json
   {
     "skip": 0,
     "batch_number": 1,
     "bucket": "npi-datalake-bronze-826997462520",
     "prefix": "npi_dentists"
   }
   ```
   - Click **"Start execution"**

3. **Monitor Progress:**
   - Watch the visual workflow graph
   - Each batch takes ~10-12 minutes
   - Pipeline will run for ~25-30 hours for all data
   - You can safely close the browser - it keeps running!

### **Option 2: Test via AWS CLI**

```bash
# Start execution
aws stepfunctions start-execution \
  --state-machine-arn $(cd terraform && terraform output -raw step_functions_arn) \
  --name "manual-test-$(date +%Y%m%d-%H%M%S)" \
  --input '{
    "skip": 0,
    "batch_number": 1,
    "bucket": "npi-datalake-bronze-826997462520",
    "prefix": "npi_dentists"
  }' \
  --region ap-southeast-1

# Check execution status
aws stepfunctions list-executions \
  --state-machine-arn $(cd terraform && terraform output -raw step_functions_arn) \
  --region ap-southeast-1 \
  --max-results 5
```

---

## 📊 Monitoring

### **Real-Time Monitoring**

**1. Step Functions Console** (Visual Graph)
   - See current state in the workflow
   - View input/output of each step
   - Track progress across batches

**2. CloudWatch Logs**
   - Step Functions logs: `/aws/states/npi-datalake-extraction-pipeline`
   - Lambda logs: `/aws/lambda/npi-dentist-extractor`

**3. S3 Bronze Bucket**
   ```bash
   # Watch files being created
   watch -n 30 'aws s3 ls s3://npi-datalake-bronze-826997462520/npi_dentists/execution_date=$(date +%Y-%m-%d)/ --human-readable'
   ```

### **Check Progress**

```bash
# Count total records extracted so far
aws athena start-query-execution \
  --query-string "SELECT COUNT(*) as total_records FROM \"npi-datalake_bronze\".npi_dentists;" \
  --result-configuration "OutputLocation=s3://npi-datalake-athena-results-826997462520/results/" \
  --work-group npi-datalake-workgroup \
  --region ap-southeast-1
```

---

## ⏱️ Expected Timeline

| Metric | Value |
|--------|-------|
| **Records per batch** | 5,000 |
| **Time per batch** | ~10-12 minutes |
| **Total dentist records** | ~1.5 million |
| **Total batches needed** | ~300 |
| **Total extraction time** | ~25-30 hours |
| **Cost per full extraction** | ~$0.10 (Lambda) + $0.05 (Step Functions) = **~$0.15** |

---

## 📅 Schedule Automatic Extraction

### **Enable Weekly Schedule**

By default, the EventBridge schedule is **disabled**. To enable weekly extractions:

**Option 1: Via AWS Console**
1. Go to: https://console.aws.amazon.com/events/home?region=ap-southeast-1
2. Find rule: `npi-datalake-weekly-extraction`
3. Click **"Enable"**

**Option 2: Via AWS CLI**
```bash
aws events enable-rule \
  --name npi-datalake-weekly-extraction \
  --region ap-southeast-1
```

**Option 3: Update Terraform**
```hcl
# In terraform/step_functions.tf, change:
is_enabled = true  # Changed from false
```
Then run:
```bash
cd terraform
terraform apply
```

**Schedule:** Every Monday at 2:00 AM UTC  
**Cron Expression:** `cron(0 2 ? * MON *)`

### **Change Schedule**

Edit `terraform/step_functions.tf`:
```hcl
schedule_expression = "cron(0 2 ? * MON *)"  # Weekly
# Or use:
# "rate(7 days)"              # Every 7 days
# "cron(0 2 1 * ? *)"         # 1st of month at 2 AM
# "cron(0 2 ? * 1 *)"         # Every Sunday at 2 AM
```

---

## 🛑 Stop/Pause Execution

### **Stop a Running Execution**

**Via Console:**
1. Go to Step Functions console
2. Select the running execution
3. Click **"Stop execution"**
4. Choose **"Abort"**

**Via CLI:**
```bash
# List running executions
aws stepfunctions list-executions \
  --state-machine-arn $(cd terraform && terraform output -raw step_functions_arn) \
  --status-filter RUNNING \
  --region ap-southeast-1

# Stop execution
aws stepfunctions stop-execution \
  --execution-arn <EXECUTION_ARN> \
  --region ap-southeast-1
```

---

## 🔄 Resume After Stopping

If you stopped at batch 50, you can resume:

```json
{
  "skip": 250000,
  "batch_number": 51,
  "bucket": "npi-datalake-bronze-826997462520",
  "prefix": "npi_dentists"
}
```

Calculate skip: `skip = (batch_number - 1) × 5000`

---

## 🧹 Troubleshooting

### **Problem: Lambda times out**

**Solution:** Lambda has 15-minute (900 second) timeout configured.  
Check: `aws lambda get-function --function-name npi-dentist-extractor --region ap-southeast-1 --query 'Configuration.Timeout'`

### **Problem: Step Functions fails with permission error**

**Solution:** Check IAM role has permissions to invoke Lambda:
```bash
aws iam get-role-policy \
  --role-name npi-datalake-step-functions-role \
  --policy-name npi-datalake-step-functions-lambda-policy \
  --region ap-southeast-1
```

### **Problem: Pipeline stops after X batches**

**Check:**
1. Lambda logs: `/aws/lambda/npi-dentist-extractor`
2. Step Functions execution events
3. API rate limits (unlikely with 5-second wait between batches)

---

## 📈 After Full Extraction

Once all data is extracted (~1.5M records):

### **1. Run Bronze Crawler**
```bash
aws glue start-crawler \
  --name npi-datalake-bronze-crawler \
  --region ap-southeast-1
```

### **2. Recreate Silver Layer**
```sql
-- In Athena, drop and recreate with full dataset
DROP TABLE IF EXISTS "npi-datalake_silver".dentists_cleaned;

CREATE TABLE "npi-datalake_silver".dentists_cleaned
WITH (
  format = 'PARQUET',
  parquet_compression = 'SNAPPY'
) AS
SELECT ... FROM "npi-datalake_bronze".npi_dentists
WHERE basic.status = 'A';
```

### **3. Recreate Gold Layer**
```sql
DROP TABLE IF EXISTS "npi-datalake_gold".dentists_by_location;

CREATE TABLE "npi-datalake_gold".dentists_by_location
WITH (
  format = 'PARQUET',
  parquet_compression = 'SNAPPY'
) AS
SELECT ... FROM "npi-datalake_silver".dentists_cleaned
GROUP BY state, city;
```

---

## 💰 Cost Management

**Ongoing Costs:**
- **Lambda:** ~$0.10 per full extraction (~300 invocations × 12 min × $0.0000166667/GB-second)
- **Step Functions:** ~$0.05 per extraction (~300 state transitions × $0.000025)
- **S3 Storage:** ~$1-2/month for ~10GB compressed data
- **Athena Queries:** ~$0.05 per 10GB scanned
- **Glue Crawlers:** ~$0.44 per hour (runs ~5 min = ~$0.04)

**Weekly Schedule Cost:** ~$0.60/month

---

## 🎯 Next Steps

After deploying Step Functions:

1. ✅ Test with a small run (2-3 batches)
2. ✅ Verify S3 files are created correctly
3. ✅ Run full extraction for all data
4. ✅ Rebuild silver/gold layers with complete dataset
5. ✅ Enable weekly schedule (optional)
6. ✅ Set up Athena queries for analysis
7. ✅ Consider adding QuickSight dashboards

---

## 📚 References

- [AWS Step Functions](https://docs.aws.amazon.com/step-functions/)
- [Step Functions Pricing](https://aws.amazon.com/step-functions/pricing/)
- [EventBridge Scheduling](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-create-rule-schedule.html)


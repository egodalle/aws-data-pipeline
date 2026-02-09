# Quick Deployment Guide

## 🎯 Choose Your Solution

### Solution 1: EC2 (Recommended - Simplest)

**Estimated Time:** 10 minutes  
**Cost:** ~$3-7/month  
**Difficulty:** ⭐ Easy

#### Step-by-Step

**1. Launch EC2 Instance**
```bash
# In AWS Console:
# - EC2 > Launch Instance
# - AMI: Amazon Linux 2023
# - Instance Type: t3.small
# - Enable "Request Spot instances" (70% cheaper!)
# - Security Group: Allow SSH from your IP
# - Key Pair: Create/select one for SSH
```

**2. Connect to Instance**
```bash
chmod 400 your-key.pem
ssh -i your-key.pem ec2-user@YOUR_EC2_IP
```

**3. Setup Environment**
```bash
# Update system
sudo yum update -y

# Install Python and pip
sudo yum install -y python3 pip git

# Install required packages
pip3 install boto3 requests
```

**4. Copy Script**
```bash
# Option A: Copy from local machine
# On your local machine:
scp -i your-key.pem ec2_script.py ec2-user@YOUR_EC2_IP:~/

# Option B: Download from S3
aws s3 cp s3://your-bucket/ec2_script.py .
```

**5. Configure AWS Credentials**
```bash
# Option A: Use IAM Role (Recommended)
# In AWS Console: EC2 > Instance > Actions > Security > Modify IAM role
# Attach role with S3 write permissions

# Option B: Configure credentials manually
aws configure
# Enter your Access Key, Secret Key, Region
```

**6. Set Environment Variables**
```bash
export S3_BUCKET="your-bucket-name"
export S3_PREFIX="raw/npi_dentists"

# Make permanent (add to ~/.bashrc)
echo 'export S3_BUCKET="your-bucket-name"' >> ~/.bashrc
echo 'export S3_PREFIX="raw/npi_dentists"' >> ~/.bashrc
```

**7. Test Run**
```bash
python3 ec2_script.py
```

**8. Schedule Daily Runs (Optional)**
```bash
# Edit crontab
crontab -e

# Add this line (runs daily at 2 AM):
0 2 * * * cd /home/ec2-user && /usr/bin/python3 ec2_script.py >> /var/log/npi_pipeline.log 2>&1

# View logs
tail -f /var/log/npi_pipeline.log
```

**9. (Optional) Auto-stop after completion**
```python
# Add this to the end of ec2_script.py if you want EC2 to stop after running
import subprocess
subprocess.run(['sudo', 'shutdown', '-h', 'now'])
```

---

### Solution 2: ECS Fargate (Recommended - Production)

**Estimated Time:** 20 minutes  
**Cost:** ~$2-4/month  
**Difficulty:** ⭐⭐ Medium

#### Step-by-Step

**1. Build Docker Image**
```bash
# Make sure Docker is installed
docker --version

# Build image
docker build -t npi-pipeline .

# Test locally
docker run -e S3_BUCKET=your-bucket -e AWS_ACCESS_KEY_ID=xxx -e AWS_SECRET_ACCESS_KEY=yyy npi-pipeline
```

**2. Push to Amazon ECR**
```bash
# Create ECR repository
aws ecr create-repository --repository-name npi-pipeline

# Login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com

# Tag image
docker tag npi-pipeline:latest YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/npi-pipeline:latest

# Push image
docker push YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/npi-pipeline:latest
```

**3. Create ECS Task Definition**
```bash
# In AWS Console:
# ECS > Task Definitions > Create new Task Definition
# - Launch Type: Fargate
# - Task Role: Create role with S3 write permissions
# - Task Memory: 2GB
# - Task CPU: 0.5 vCPU
# - Container: YOUR_ACCOUNT_ID.dkr.ecr.us-east-1.amazonaws.com/npi-pipeline:latest
# - Environment Variables:
#   - S3_BUCKET = your-bucket-name
#   - S3_PREFIX = raw/npi_dentists
```

**4. Create ECS Cluster**
```bash
# In AWS Console:
# ECS > Clusters > Create Cluster
# - Cluster Name: npi-pipeline-cluster
# - Infrastructure: AWS Fargate
```

**5. Schedule with EventBridge**
```bash
# In AWS Console:
# EventBridge > Rules > Create rule
# - Name: npi-daily-run
# - Rule Type: Schedule
# - Schedule: Cron expression: 0 2 * * ? *  (2 AM daily)
# - Target: ECS Task
# - Cluster: npi-pipeline-cluster
# - Task Definition: your-task-definition
# - Launch Type: Fargate
# - Subnets: Select your VPC subnets
# - Security Group: Default
```

**Done!** Fargate will run your task daily at 2 AM.

---

### Solution 3: Lambda with Self-Invocation

**Estimated Time:** 15 minutes  
**Cost:** ~$1-3/month  
**Difficulty:** ⭐⭐ Medium

#### Step-by-Step

**1. Package Lambda Function**
```bash
# Create package directory
mkdir lambda_package
cd lambda_package

# Install dependencies
pip install requests -t .

# Copy function
cp ../lambda_function_paginated.py .

# Rename to lambda_function.py (Lambda convention)
mv lambda_function_paginated.py lambda_function.py

# Create ZIP
zip -r ../lambda_function.zip .
cd ..
```

**2. Update Lambda Function**
```bash
# Upload via AWS CLI
aws lambda update-function-code \
  --function-name your-function-name \
  --zip-file fileb://lambda_function.zip

# Or upload via AWS Console:
# Lambda > Functions > Your Function > Upload from > .zip file
```

**3. Update Lambda Configuration**
```bash
# Update timeout to 15 minutes
aws lambda update-function-configuration \
  --function-name your-function-name \
  --timeout 900 \
  --memory-size 512

# Or in AWS Console:
# Lambda > Functions > Your Function > Configuration > General Configuration
# - Timeout: 15 minutes
# - Memory: 512 MB
```

**4. Add Lambda Self-Invoke Permission**
```bash
# Get your function ARN
aws lambda get-function --function-name your-function-name

# Add to Lambda execution role's policy:
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:REGION:ACCOUNT:function:your-function-name"
}

# Or in AWS Console:
# Lambda > Functions > Your Function > Configuration > Permissions
# Click on Role name > Add Permissions > Attach Policies
# Create inline policy with above JSON
```

**5. Test First Invocation**
```bash
# Create test event with this JSON:
{
  "skip": 0,
  "batch_number": 1
}

# Run test
aws lambda invoke \
  --function-name your-function-name \
  --payload '{"skip":0,"batch_number":1}' \
  response.json

# Check response
cat response.json
```

**6. Monitor Progress**
```bash
# Check CloudWatch Logs
aws logs tail /aws/lambda/your-function-name --follow

# Or in AWS Console:
# CloudWatch > Log Groups > /aws/lambda/your-function-name
```

**7. Schedule Initial Trigger (Optional)**
```bash
# Create EventBridge rule to trigger first invocation daily
# EventBridge > Rules > Create rule
# - Schedule: Cron expression
# - Target: Lambda function
# - Constant JSON input: {"skip":0,"batch_number":1}
```

---

### Solution 4: AWS Step Functions

**Estimated Time:** 25 minutes  
**Cost:** ~$2-5/month  
**Difficulty:** ⭐⭐⭐ Hard

#### Step-by-Step

**1. Deploy Lambda** (Follow Solution 3, Steps 1-4)

**2. Create Step Functions State Machine**
```bash
# In AWS Console:
# Step Functions > State Machines > Create state machine

# Choose: "Write your workflow in code"
# Definition: Copy contents from step_functions_definition.json
# Replace YOUR_LAMBDA_FUNCTION_NAME with your Lambda ARN
```

**3. Configure IAM Role**
```bash
# Step Functions needs permission to invoke Lambda
# The wizard will create a role automatically
# Or manually add this policy:
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:REGION:ACCOUNT:function:your-function-name"
}
```

**4. Test Execution**
```bash
# Start execution with input:
{
  "skip": 0,
  "batch_number": 1,
  "bucket": "your-bucket-name",
  "prefix": "raw/npi_dentists"
}

# Or via CLI:
aws stepfunctions start-execution \
  --state-machine-arn YOUR_STATE_MACHINE_ARN \
  --input '{"skip":0,"batch_number":1,"bucket":"your-bucket","prefix":"raw/npi_dentists"}'
```

**5. Schedule with EventBridge**
```bash
# EventBridge > Rules > Create rule
# - Schedule: Cron expression
# - Target: Step Functions state machine
# - Input: Paste the JSON from step 4
```

**6. Monitor Execution**
```bash
# Step Functions > State Machines > Your Machine > Executions
# Click on execution to see visual workflow and logs
```

---

## 🔍 IAM Permissions Required

### For All Solutions
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:PutObjectAcl"
      ],
      "Resource": "arn:aws:s3:::your-bucket-name/*"
    }
  ]
}
```

### Additional for Lambda Self-Invocation
```json
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:REGION:ACCOUNT:function:your-function-name"
}
```

### Additional for Step Functions
```json
{
  "Effect": "Allow",
  "Action": "lambda:InvokeFunction",
  "Resource": "arn:aws:lambda:REGION:ACCOUNT:function:your-function-name"
}
```

---

## 🧪 Testing

### Test Each Solution

**EC2:**
```bash
ssh -i your-key.pem ec2-user@YOUR_EC2_IP
python3 ec2_script.py
# Should see progress logs and completion message
```

**Lambda:**
```bash
aws lambda invoke \
  --function-name your-function-name \
  --payload '{"skip":0,"batch_number":1}' \
  response.json
cat response.json
```

**Verify S3 Output:**
```bash
aws s3 ls s3://your-bucket-name/raw/npi_dentists/
# Should see execution_date=YYYY-MM-DD/ directories
```

---

## 🐛 Troubleshooting

### Issue: Lambda still times out
- ✅ Check timeout is set to 900 seconds (15 min)
- ✅ Reduce BATCH_SIZE in lambda_function_paginated.py
- ✅ Check CloudWatch logs for errors

### Issue: Permission denied
- ✅ Check IAM role has S3 write permissions
- ✅ Check bucket policy allows your role
- ✅ For EC2: Attach IAM role to instance

### Issue: No data in S3
- ✅ Check environment variables are set correctly
- ✅ Check S3_BUCKET name is correct
- ✅ Check CloudWatch/terminal logs for errors

### Issue: API rate limiting
- ✅ Increase backoff_factor in requests_session()
- ✅ Add time.sleep(1) between API calls
- ✅ Reduce LIMIT to 100 instead of 200

---

## 📊 Cost Estimates (US East)

| Solution | Setup Cost | Monthly Cost | Annual Cost |
|----------|-----------|--------------|-------------|
| EC2 On-Demand | $0 | $7.49 | $89.88 |
| EC2 Spot | $0 | $3.12 | $37.44 |
| ECS Fargate | $0 | $2-4 | $24-48 |
| Lambda | $0 | $1-3 | $12-36 |
| Step Functions | $0 | $2-5 | $24-60 |

**Assumptions:** Running once daily, ~30-45 min execution

---

## 🎓 My Recommendation for You

**Start with EC2 Spot Instance:**
1. Cheapest (~$3/month)
2. Simplest to implement
3. No code changes needed
4. Can run as long as needed
5. Easy to debug

**Then migrate to ECS Fargate when:**
- You want better scalability
- You need multiple pipelines
- You want containerization benefits

---

Need help with deployment? Let me know which solution you chose!


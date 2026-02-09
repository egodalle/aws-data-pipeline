# AWS Data Lakehouse Terraform Infrastructure

Production-ready Terraform configuration for a Bronze/Silver/Gold data lakehouse architecture with AWS Glue, Athena, and comprehensive cost monitoring.

---

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Data Lakehouse Architecture              │
└─────────────────────────────────────────────────────────────┘

┌─────────────┐
│  Raw Data   │  (External Sources: APIs, Databases, etc.)
└──────┬──────┘
       │
       ▼
┌─────────────────────────────────────────────────────────────┐
│  Bronze Layer (S3)                                          │
│  - Raw, unprocessed data                                    │
│  - Immutable source of truth                                │
│  - Partitioned by ingestion date                            │
│  - Versioning enabled                                       │
└──────────────────┬──────────────────────────────────────────┘
                   │
       ┌───────────┴───────────┐
       │   AWS Glue Crawler    │ (Schema discovery)
       └───────────┬───────────┘
                   │
                   ▼
       ┌─────────────────────┐
       │  Glue Data Catalog  │ (Metadata & Schema)
       └─────────────────────┘
                   │
       ┌───────────┴───────────┐
       │  ETL/Transformation    │ (Lambda, Glue Jobs, etc.)
       └───────────┬───────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│  Silver Layer (S3)                                          │
│  - Cleaned, validated data                                  │
│  - Standardized formats (Parquet)                           │
│  - Deduplication and quality checks                         │
│  - Business logic applied                                   │
└──────────────────┬──────────────────────────────────────────┘
                   │
       ┌───────────┴───────────┐
       │   AWS Glue Crawler    │
       └───────────┬───────────┘
                   │
       ┌───────────┴───────────┐
       │  Aggregation/Joins     │
       └───────────┬───────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│  Gold Layer (S3)                                            │
│  - Business-level aggregates                                │
│  - Analytics-ready datasets                                 │
│  - Optimized for query performance                          │
│  - Star/snowflake schemas                                   │
└──────────────────┬──────────────────────────────────────────┘
                   │
       ┌───────────┴───────────┐
       │   AWS Glue Crawler    │
       └───────────┬───────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│  Amazon Athena                                              │
│  - SQL query engine                                         │
│  - Serverless analytics                                     │
│  - Query all layers                                         │
└─────────────────────────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│  Analytics & BI Tools                                       │
│  - QuickSight, Tableau, Power BI                            │
│  - Jupyter Notebooks                                        │
│  - Custom applications                                      │
└─────────────────────────────────────────────────────────────┘

Monitoring & Governance:
┌─────────────────────────────────────────────────────────────┐
│  AWS Budgets → Cost Alerts → SNS → Email Notifications     │
│  CloudWatch → Metrics & Alarms → Dashboard                  │
└─────────────────────────────────────────────────────────────┘
```

---

## 📦 What This Terraform Creates

### S3 Buckets (4 buckets)
- ✅ **Bronze Layer**: Raw data ingestion
- ✅ **Silver Layer**: Cleaned and transformed data
- ✅ **Gold Layer**: Analytics-ready aggregated data
- ✅ **Athena Results**: Query result storage

### AWS Glue
- ✅ **3 Catalog Databases**: One per layer (bronze/silver/gold)
- ✅ **3 Crawlers**: Automatic schema discovery for each layer
- ✅ **IAM Roles**: Properly configured permissions

### Amazon Athena
- ✅ **Workgroup**: Dedicated query execution environment
- ✅ **Named Queries**: Example queries for quick start
- ✅ **Result Configuration**: Encrypted result storage

### Cost Management
- ✅ **3 Budget Alerts**: Overall, S3-specific, Athena-specific
- ✅ **SNS Topic**: Email notifications for budget alerts
- ✅ **Multi-threshold Alerts**: 80%, 90%, 100% notifications

### Security & Best Practices
- ✅ **Encryption**: Server-side encryption (SSE-S3) for all buckets
- ✅ **Versioning**: Enabled for data protection
- ✅ **Public Access Block**: All buckets blocked from public access
- ✅ **Lifecycle Policies**: Automatic data archival to Glacier
- ✅ **IAM Least Privilege**: Minimal required permissions

---

## 🚀 Quick Start

### Prerequisites

1. **Install Terraform**
   ```bash
   # macOS
   brew install terraform
   
   # Verify installation
   terraform version
   ```

2. **Configure AWS CLI**
   ```bash
   aws configure
   # Enter your Access Key ID, Secret Key, Region (us-east-1), Format (json)
   ```

3. **Verify AWS Access**
   ```bash
   aws sts get-caller-identity
   ```

### Deployment Steps

```bash
# 1. Navigate to terraform directory
cd "/Users/edgodalle/AWS Data Pipeline/terraform"

# 2. Create your variables file
cp terraform.tfvars.example terraform.tfvars

# 3. Edit terraform.tfvars with your settings
# IMPORTANT: Update these values:
#   - budget_alert_emails: Your email addresses
#   - project_name: Your project name
#   - monthly_budget_limit: Your budget
nano terraform.tfvars

# 4. Initialize Terraform
terraform init

# 5. Preview changes
terraform plan

# 6. Deploy infrastructure (review carefully!)
terraform apply

# 7. Confirm with 'yes' when prompted
```

**Deployment time**: ~3-5 minutes

---

## 📝 Configuration

### Required Variables (terraform.tfvars)

```hcl
# MUST CHANGE THESE:
budget_alert_emails = ["your-email@example.com"]
project_name        = "your-project-name"

# OPTIONAL (but recommended to review):
aws_region           = "us-east-1"
environment          = "sandbox"
monthly_budget_limit = "50.00"
```

### Optional Advanced Configuration

```hcl
# Crawler schedule (cron format)
glue_crawler_schedule = "cron(0 2 * * ? *)"  # Daily at 2 AM UTC

# Data retention
athena_results_retention_days  = 30  # Days
bronze_glacier_transition_days = 90  # Days before archival

# Cost limits
s3_budget_limit     = "20.00"
athena_budget_limit = "10.00"
```

---

## 💰 Cost Estimation

### Sandbox Environment (1 week)
- **Total**: ~$10/week (~$40/month)
- See `cost_estimation.md` for detailed breakdown

### Production Environment
- **Light**: $100-200/month
- **Medium**: $500-1000/month
- **Heavy**: $1000+/month

### Cost Optimization Tips
1. Use Parquet format instead of JSON (70% cost reduction on Athena)
2. Partition your data by date (50-90% scan reduction)
3. Run crawlers only when needed (70% Glue cost reduction)
4. Set up lifecycle policies for old data
5. Enable S3 Intelligent Tiering

---

## 📊 Using Your Data Lakehouse

### 1. Upload Data to Bronze Layer

```bash
# Get bucket name from Terraform output
terraform output bronze_bucket_name

# Upload your data
aws s3 cp your-data.json s3://$(terraform output -raw bronze_bucket_name)/npi_dentists/execution_date=2026-02-08/

# Or sync an entire directory
aws s3 sync ./local-data/ s3://$(terraform output -raw bronze_bucket_name)/npi_dentists/
```

### 2. Run Glue Crawler

```bash
# Start crawler to discover schema
aws glue start-crawler --name $(terraform output -raw glue_crawler_bronze)

# Check crawler status
aws glue get-crawler --name $(terraform output -raw glue_crawler_bronze)
```

Wait ~2-5 minutes for crawler to complete.

### 3. Query Data with Athena

```bash
# Open Athena console
terraform output athena_console_url

# Or use AWS CLI
aws athena start-query-execution \
  --query-string "SELECT * FROM $(terraform output -raw glue_database_bronze).npi_dentists LIMIT 10;" \
  --result-configuration "OutputLocation=s3://$(terraform output -raw athena_results_bucket_name)/results/" \
  --work-group $(terraform output -raw athena_workgroup_name)
```

### 4. Example Athena Queries

```sql
-- List all tables in bronze database
SHOW TABLES IN npi_datalake_bronze;

-- Query dentist data
SELECT 
    number,
    basic.first_name,
    basic.last_name,
    addresses[1].city,
    addresses[1].state
FROM npi_datalake_bronze.npi_dentists
WHERE addresses[1].state = 'CA'
LIMIT 10;

-- Count records by state
SELECT 
    addresses[1].state as state,
    COUNT(*) as dentist_count
FROM npi_datalake_bronze.npi_dentists
GROUP BY addresses[1].state
ORDER BY dentist_count DESC;
```

---

## 🔄 Data Pipeline Workflow

### Bronze Layer (Raw Data)
```bash
# 1. Ingest raw data (from Lambda, API, etc.)
aws s3 cp raw-data.json s3://bronze-bucket/source/date=2026-02-08/

# 2. Run crawler to update schema
aws glue start-crawler --name bronze-crawler

# 3. Verify table created
aws glue get-tables --database-name npi_datalake_bronze
```

### Silver Layer (Cleaned Data)
```bash
# 1. Transform data (use Glue Job, Lambda, Athena CTAS)
# Example: Create cleaned table with Athena
aws athena start-query-execution \
  --query-string "
    CREATE TABLE npi_datalake_silver.dentists_cleaned
    WITH (
      format = 'PARQUET',
      parquet_compression = 'SNAPPY'
    ) AS
    SELECT 
      number,
      basic.first_name as first_name,
      basic.last_name as last_name,
      addresses[1].city as city,
      addresses[1].state as state
    FROM npi_datalake_bronze.npi_dentists
    WHERE addresses[1].state IS NOT NULL
  " \
  --work-group npi-datalake-workgroup

# 2. Run crawler on silver layer
aws glue start-crawler --name silver-crawler
```

### Gold Layer (Analytics-Ready)
```bash
# 1. Create aggregated views
# Example: Dentists by state
aws athena start-query-execution \
  --query-string "
    CREATE TABLE npi_datalake_gold.dentists_by_state
    WITH (
      format = 'PARQUET'
    ) AS
    SELECT 
      state,
      COUNT(*) as total_dentists,
      COUNT(DISTINCT city) as cities_covered
    FROM npi_datalake_silver.dentists_cleaned
    GROUP BY state
  " \
  --work-group npi-datalake-workgroup

# 2. Run crawler on gold layer
aws glue start-crawler --name gold-crawler
```

---

## 🔍 Monitoring & Alerts

### Check Budget Status

```bash
# List all budgets
aws budgets describe-budgets --account-id $(aws sts get-caller-identity --query Account --output text)

# Get budget details
aws budgets describe-budget \
  --account-id $(aws sts get-caller-identity --query Account --output text) \
  --budget-name npi-datalake-monthly-budget
```

### View Cost and Usage

```bash
# Get month-to-date costs
aws ce get-cost-and-usage \
  --time-period Start=$(date -u -d "$(date +%Y-%m-01)" +%Y-%m-%d),End=$(date -u +%Y-%m-%d) \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --filter file://cost-filter.json

# Create cost-filter.json:
{
  "Tags": {
    "Key": "Project",
    "Values": ["npi-datalake"]
  }
}
```

### Monitor Glue Crawler Runs

```bash
# Get crawler metrics
aws glue get-crawler-metrics

# View crawler history
aws glue list-crawls --crawler-name npi-datalake-bronze-crawler
```

---

## 🛠️ Management Commands

### Update Infrastructure

```bash
# Pull latest code
git pull

# Preview changes
terraform plan

# Apply changes
terraform apply
```

### Scale Up/Down

Edit `terraform.tfvars`:
```hcl
# Increase budget for production
monthly_budget_limit = "200.00"

# Adjust crawler frequency
glue_crawler_schedule = "cron(0 */6 * * ? *)"  # Every 6 hours
```

Then apply:
```bash
terraform apply
```

### Destroy Infrastructure

⚠️ **WARNING**: This will delete all data!

```bash
# Preview what will be destroyed
terraform plan -destroy

# Destroy all resources
terraform destroy

# Confirm with 'yes' when prompted
```

**Before destroying**:
1. Backup important data from S3
2. Export Athena queries
3. Document Glue catalog schemas

---

## 🔒 Security Best Practices

### 1. Bucket Security
- ✅ All buckets have public access blocked
- ✅ Server-side encryption enabled
- ✅ Versioning enabled for data protection
- ✅ Lifecycle policies for data management

### 2. IAM Security
- ✅ Least privilege access
- ✅ Service-specific roles
- ✅ No hardcoded credentials

### 3. Data Governance
```bash
# Enable S3 Object Lock (immutability)
aws s3api put-object-lock-configuration \
  --bucket bronze-bucket \
  --object-lock-configuration 'ObjectLockEnabled=Enabled'

# Enable CloudTrail for audit logging
aws cloudtrail create-trail \
  --name datalake-audit \
  --s3-bucket-name audit-logs-bucket
```

### 4. Network Security
```bash
# Restrict access to specific VPCs (optional)
# Add VPC endpoint policies in variables.tf
```

---

## 📚 Terraform Outputs

After deployment, Terraform provides useful outputs:

```bash
# View all outputs
terraform output

# Get specific output
terraform output bronze_bucket_name

# Get helpful commands
terraform output helpful_commands

# Open Athena console
open $(terraform output -raw athena_console_url)

# Open Glue console
open $(terraform output -raw glue_console_url)
```

---

## 🐛 Troubleshooting

### Issue: Terraform init fails

```bash
# Clear cache and reinitialize
rm -rf .terraform
terraform init
```

### Issue: Budget emails not received

1. Check SNS subscription confirmation email
2. Confirm subscription by clicking link
3. Check spam folder

```bash
# List SNS subscriptions
aws sns list-subscriptions-by-topic \
  --topic-arn $(terraform output -raw sns_topic_cost_alerts)
```

### Issue: Glue crawler fails

```bash
# Check crawler logs
aws glue get-crawler --name bronze-crawler

# Common fixes:
# 1. Verify S3 bucket has data
# 2. Check IAM role permissions
# 3. Ensure data format is supported (JSON, CSV, Parquet)
```

### Issue: Athena query fails

```bash
# Common issues:
# 1. Table doesn't exist → Run crawler first
# 2. Partition not found → Use MSCK REPAIR TABLE
# 3. Syntax error → Check query syntax

# Repair partitions
aws athena start-query-execution \
  --query-string "MSCK REPAIR TABLE npi_datalake_bronze.npi_dentists;" \
  --work-group npi-datalake-workgroup
```

---

## 📖 Additional Resources

- [AWS Glue Documentation](https://docs.aws.amazon.com/glue/)
- [Amazon Athena Documentation](https://docs.aws.amazon.com/athena/)
- [S3 Best Practices](https://docs.aws.amazon.com/AmazonS3/latest/userguide/best-practices.html)
- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Cost Optimization Guide](./cost_estimation.md)

---

## 🎓 Next Steps

1. ✅ Deploy infrastructure with `terraform apply`
2. ✅ Upload sample data to bronze bucket
3. ✅ Run Glue crawler to discover schema
4. ✅ Query data with Athena
5. ✅ Set up transformation pipeline (Lambda/Glue Jobs)
6. ✅ Create silver and gold layer datasets
7. ✅ Connect BI tools (QuickSight, Tableau)
8. ✅ Monitor costs and optimize

---

## 💬 Support

For issues or questions:
1. Check `cost_estimation.md` for cost-related questions
2. Review Terraform documentation
3. Check AWS service documentation
4. Review CloudWatch logs for errors

---

**Happy Data Engineering! 🚀**


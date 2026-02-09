# AWS Data Lakehouse - 5 Minute Quick Start

## 🚀 Deploy in 5 Minutes

### Prerequisites
- ✅ AWS CLI configured (`aws configure`)
- ✅ Terraform installed (`brew install terraform`)

### Deployment

```bash
# 1. Navigate to terraform directory
cd "/Users/edgodalle/AWS Data Pipeline/terraform"

# 2. Copy and edit configuration
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars  # Update email and project name

# 3. Deploy with automated script
chmod +x deploy.sh
./deploy.sh

# Or deploy manually
terraform init
terraform plan
terraform apply
```

### What You Get

✅ **4 S3 Buckets**: Bronze/Silver/Gold + Athena results  
✅ **3 Glue Databases**: One per lakehouse layer  
✅ **3 Glue Crawlers**: Automatic schema discovery  
✅ **1 Athena Workgroup**: SQL query engine  
✅ **3 Budget Alerts**: Cost monitoring

### Cost: ~$10/week

---

## 📦 Upload Your First Data

```bash
# Get bronze bucket name
BRONZE=$(terraform output -raw bronze_bucket_name)

# Upload data
aws s3 cp your-data.json s3://$BRONZE/npi/date=2026-02-08/

# Run crawler
aws glue start-crawler --name $(terraform output -raw glue_crawler_bronze)

# Wait 2-5 minutes for crawler...

# Query with Athena
open $(terraform output -raw athena_console_url)
```

---

## 🔍 Query Your Data

```sql
-- In Athena console:
SELECT * FROM npi_datalake_bronze.npi LIMIT 10;
```

---

## 💰 Monitor Costs

```bash
# View outputs
terraform output

# Check budget
aws budgets describe-budgets --account-id $(aws sts get-caller-identity --query Account --output text)
```

---

## 🗑️ Clean Up

```bash
# WARNING: Deletes everything!
chmod +x destroy.sh
./destroy.sh

# Or manually
terraform destroy
```

---

## 📚 Full Documentation

- **README.md**: Complete guide
- **cost_estimation.md**: Detailed cost breakdown
- **main.tf**: Infrastructure code

---

## 🎯 Next Steps

1. Upload your NPI data to bronze bucket
2. Run Step Functions pipeline (from parent directory)
3. Create silver/gold transformations
4. Build dashboards in QuickSight

**Happy Data Engineering! 🚀**


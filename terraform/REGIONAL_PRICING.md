# Regional Pricing - Asia Pacific (Singapore)

## Your Region: ap-southeast-1

### Price Comparison: ap-southeast-1 vs us-east-1

| Service | US East (N. Virginia) | Singapore (ap-southeast-1) | Difference |
|---------|----------------------|----------------------------|------------|
| **S3 Standard Storage** | $0.023/GB | $0.025/GB | +8.7% |
| **S3 PUT Requests** | $0.005/1000 | $0.005/1000 | Same |
| **S3 GET Requests** | $0.0004/1000 | $0.0004/1000 | Same |
| **Glue DPU Hour** | $0.44/DPU-hour | $0.44/DPU-hour | Same |
| **Athena (per TB scanned)** | $5.00/TB | $5.00/TB | Same |
| **Data Transfer OUT** | $0.09/GB (first 10TB) | $0.12/GB (first 10TB) | +33% |

---

## Updated Cost Estimation for ap-southeast-1

### One Week Sandbox Environment

#### S3 Storage (Updated)
```
Bronze Layer:
- Storage: 3.5 GB × $0.025/GB = $0.088/week (was $0.08)

Silver Layer:
- Storage: 2.8 GB × $0.025/GB = $0.070/week (was $0.06)

Gold Layer:
- Storage: 0.7 GB × $0.025/GB = $0.018/week (was $0.02)

Athena Results:
- Storage: 0.35 GB × $0.025/GB = $0.009/week (was $0.008)

Total S3 Weekly: $0.185/week (was $0.17)
Difference: +$0.015/week (+8.8%)
```

#### Other Services (No Change)
```
Glue Crawlers: $1.54/week (same)
Athena Queries: $0.88/week (same)
AWS Budgets: $0.42/week (same)
CloudWatch: $6.80/week (same)
```

### Updated Total Costs

| Period | Singapore (ap-southeast-1) | US East (us-east-1) | Difference |
|--------|---------------------------|---------------------|------------|
| **Weekly** | **$9.83/week** | $9.81/week | +$0.02 (+0.2%) |
| **Monthly** | **$39.32/month** | $39.24/month | +$0.08 (+0.2%) |

**Impact**: Minimal cost difference (~$0.96/year)

---

## Regional Considerations

### Advantages of ap-southeast-1 (Singapore)

✅ **Lower Latency**
- Faster data access for Asia-Pacific users
- Better query performance for regional teams
- Reduced data transfer latency

✅ **Data Residency**
- Data stays in Asia-Pacific region
- Compliance with regional data regulations
- PDPA (Singapore) compliance

✅ **Disaster Recovery**
- Geographic diversity from US-based systems
- Business continuity for APAC operations

### Disadvantages

❌ **Slightly Higher Costs**
- Storage: +8.7% more expensive
- Data transfer OUT: +33% more expensive
- Overall impact: Minimal for most workloads

❌ **Limited Free Tier**
- Some AWS services have regional free tier limits
- Check individual service free tier availability

---

## Cost Optimization for Singapore Region

### 1. Minimize Data Transfer OUT
```
⚠️ Data transfer OUT is 33% more expensive in Singapore

Optimization strategies:
- Keep analytics workloads in the same region
- Use VPC endpoints for S3 access (free)
- Cache frequently accessed data
- Use CloudFront for global content delivery

Savings: Up to $10-20/month on heavy data transfer workloads
```

### 2. Use S3 Intelligent-Tiering
```
Singapore pricing:
- S3 Standard: $0.025/GB
- S3 IA (Infrequent Access): $0.0200/GB (-20%)
- S3 Glacier Instant: $0.005/GB (-80%)

For bronze layer after 90 days:
3.5 GB × $0.005 = $0.0175/week (vs $0.088)
Savings: $0.07/week = $3.64/year per GB
```

### 3. Right-Size Glue Crawlers
```
Glue DPU pricing is the same globally: $0.44/DPU-hour

Optimization (same as any region):
- Schedule crawlers only when needed
- Use event-driven triggers
- Reduce DPU allocation if possible

Current: 3.5 DPU-hours/week = $1.54
Optimized: 1.5 DPU-hours/week = $0.66
Savings: $0.88/week = $45.76/year
```

### 4. Optimize Athena Queries
```
Athena pricing is global: $5.00/TB

Same optimization strategies:
- Use partitioning (50-90% reduction)
- Use Parquet format (70% reduction)
- Compress data with Snappy

Current: 350 GB/week = $1.75
Optimized: 50 GB/week = $0.25
Savings: $1.50/week = $78/year
```

---

## Singapore-Specific Best Practices

### 1. Data Transfer Strategy
```
✅ DO:
- Keep compute and storage in same region
- Use VPC endpoints (free transfer)
- Process data locally before transferring

❌ AVOID:
- Cross-region replication unless necessary
- Downloading large datasets for local processing
- Frequent transfers to other regions
```

### 2. Multi-Region Architecture
```
If you need multi-region setup:

Primary: ap-southeast-1 (Singapore)
DR/Backup: ap-southeast-2 (Sydney) or ap-northeast-1 (Tokyo)

Cross-region replication costs:
- S3 replication: $0.020/GB
- Data transfer: $0.09/GB
Total: $0.11/GB for disaster recovery
```

### 3. Compliance & Data Residency
```
Singapore data protection regulations:
✅ PDPA (Personal Data Protection Act)
✅ Data must stay in approved regions
✅ Clear data retention policies required

Terraform configuration already includes:
- Encryption at rest (SSE-S3)
- Versioning for data protection
- Lifecycle policies for retention
- Access logging capabilities
```

---

## Regional Service Availability

### Available in ap-southeast-1 ✅
- Amazon S3 (All storage classes)
- AWS Glue (Catalog, Crawlers, ETL)
- Amazon Athena
- AWS Lambda
- AWS Step Functions
- Amazon CloudWatch
- AWS Budgets
- AWS Cost Explorer
- Amazon SNS
- Amazon EventBridge

### Limited Availability ⚠️
- Some newer AWS services may launch in US regions first
- Check service availability: https://aws.amazon.com/about-aws/global-infrastructure/regional-product-services/

---

## Updated Monthly Budget Recommendations

### Sandbox/Development (Singapore)
```
Recommended Budget: $50/month

Breakdown:
- S3: $3 (vs $2 in US)
- Glue: $6
- Athena: $5
- Monitoring: $30
- Buffer: $6

Set in terraform.tfvars:
monthly_budget_limit = "50.00"
```

### Production (Singapore)
```
Recommended Budget: $150-250/month

Breakdown:
- S3: $20-40
- Glue: $30-60
- Athena: $40-80
- Monitoring: $40-50
- Buffer: $20-20

Set in terraform.tfvars:
monthly_budget_limit = "250.00"
```

---

## Cost Monitoring Commands

### Check Singapore Region Costs

```bash
# Set region
export AWS_REGION=ap-southeast-1

# Get current month costs for Singapore
aws ce get-cost-and-usage \
  --time-period Start=$(date -u -d "$(date +%Y-%m-01)" +%Y-%m-%d),End=$(date -u +%Y-%m-%d) \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=DIMENSION,Key=SERVICE \
  --filter file://region-filter.json

# region-filter.json:
{
  "Dimensions": {
    "Key": "REGION",
    "Values": ["ap-southeast-1"]
  }
}
```

### Compare with US East

```bash
# Get costs for us-east-1 (for comparison)
aws ce get-cost-and-usage \
  --time-period Start=$(date -u -d "$(date +%Y-%m-01)" +%Y-%m-%d),End=$(date -u +%Y-%m-%d) \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --filter '{"Dimensions":{"Key":"REGION","Values":["us-east-1"]}}'
```

---

## Migration Considerations

### If You Need to Change Regions Later

**From Singapore to Another Region:**

```bash
# 1. Create new infrastructure in target region
cd terraform
terraform workspace new us-east-1

# 2. Update variables
aws_region = "us-east-1"

# 3. Deploy in new region
terraform apply

# 4. Copy data using S3 cross-region replication or:
aws s3 sync \
  s3://source-bucket-ap-southeast-1 \
  s3://target-bucket-us-east-1 \
  --source-region ap-southeast-1 \
  --region us-east-1

# Note: This will incur data transfer costs!
# Cost: ~$0.09/GB for transfer
```

**Estimated Migration Costs:**
- 100 GB data transfer: ~$9
- Testing/validation: ~$20
- Dual-running period: ~$80/month
- **Total one-time**: ~$30-50

---

## Summary

**Singapore Region (ap-southeast-1) Impact:**

✅ **Minimal Cost Difference**: Only ~$1/year more than US East  
✅ **Better Latency**: For Asia-Pacific users  
✅ **Compliance**: Singapore data residency  
✅ **Same Features**: All services available  

⚠️ **Watch Out For**:
- Data transfer OUT costs (+33%)
- Keep workloads in same region
- Monitor cross-region data movement

**Recommendation**: 
Singapore is an excellent choice for APAC operations. The minimal cost difference (~0.2%) is negligible compared to the latency and compliance benefits.

---

## Quick Reference Card

```
╔═══════════════════════════════════════════════════════════╗
║  Singapore Region (ap-southeast-1) - Quick Facts          ║
╠═══════════════════════════════════════════════════════════╣
║  Weekly Cost:     $9.83 (sandbox)                         ║
║  Monthly Cost:    $39.32 (sandbox)                        ║
║  vs US East:      +$0.08/month (+0.2%)                    ║
║  Latency:         Lower for APAC users                    ║
║  Compliance:      PDPA compliant                          ║
║  Availability:    All services available                  ║
╚═══════════════════════════════════════════════════════════╝
```

**Your Terraform is already configured for ap-southeast-1! 🚀**


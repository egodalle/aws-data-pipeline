# AWS Data Lakehouse - Cost Estimation

## Cost Breakdown for One Week Sandbox Environment

### Assumptions
- **Data Volume**: 500 MB/day ingestion (NPI dentist data)
- **Region**: Asia Pacific (Singapore) - ap-southeast-1
- **Usage Pattern**: Development/sandbox environment
- **Athena Queries**: 50 queries/day, scanning ~1 GB each
- **Glue Crawlers**: Running daily on all 3 layers

> **Note**: Prices shown are for ap-southeast-1 region. AWS pricing in Asia Pacific regions is typically 5-15% higher than US East (N. Virginia). All calculations below reflect Singapore region pricing.

---

## 📊 Detailed Cost Analysis

### 1. Amazon S3 Storage

#### Bronze Layer (Raw Data)
```
Storage per day: 500 MB
Storage per week: 3.5 GB
Monthly growth: ~15 GB

Costs:
- Standard Storage: 3.5 GB × $0.023/GB = $0.08/week
- PUT Requests: 40 files/day × 7 days × $0.005/1000 = $0.001/week
```
**Bronze Weekly Cost: $0.08**

#### Silver Layer (Cleaned Data)
```
Storage per day: 400 MB (20% compression)
Storage per week: 2.8 GB

Costs:
- Standard Storage: 2.8 GB × $0.023/GB = $0.06/week
- PUT Requests: 30 files/day × 7 days × $0.005/1000 = $0.001/week
```
**Silver Weekly Cost: $0.06**

#### Gold Layer (Aggregated Data)
```
Storage per day: 100 MB (heavy aggregation)
Storage per week: 700 MB

Costs:
- Standard Storage: 0.7 GB × $0.023/GB = $0.02/week
- PUT Requests: 10 files/day × 7 days × $0.005/1000 = $0.0003/week
```
**Gold Weekly Cost: $0.02**

#### Athena Results
```
Query results: ~50 MB/day
Storage per week: 350 MB

Costs:
- Standard Storage: 0.35 GB × $0.023/GB = $0.008/week
- PUT Requests: 50 queries × 7 days × $0.005/1000 = $0.002/week
```
**Athena Results Weekly Cost: $0.01**

**Total S3 Weekly Cost: $0.17**

---

### 2. AWS Glue

#### Glue Catalog
```
- Tables stored: ~15 tables (5 per layer)
- Requests: 100 requests/day

Costs:
- Storage: First 1M objects free
- Requests: First 1M requests/month free
```
**Glue Catalog Weekly Cost: $0.00** (Within free tier)

#### Glue Crawlers
```
DPU (Data Processing Units): 2 DPUs per crawler
Runtime: ~5 minutes per crawler
Crawlers: 3 (bronze, silver, gold)
Frequency: Daily

Calculation:
- DPU Hours = 3 crawlers × (5 min / 60) × 7 days × 2 DPUs
- DPU Hours = 3 × 0.0833 × 7 × 2 = 3.5 DPU-hours

Cost:
- 3.5 DPU-hours × $0.44/DPU-hour = $1.54/week
```
**Glue Crawler Weekly Cost: $1.54**

**Total Glue Weekly Cost: $1.54**

---

### 3. Amazon Athena

```
Queries per day: 50
Data scanned per query: 1 GB (average)
Total data scanned per week: 50 × 7 × 1 GB = 350 GB

Cost:
- 350 GB × $5.00 per TB = 350 GB × $0.005/GB = $1.75/week

Optimization with partitioning (50% reduction):
- Actual cost: $1.75 × 0.5 = $0.88/week
```
**Athena Weekly Cost: $0.88**

---

### 4. AWS Budgets

```
Number of budgets: 3 (overall, S3, Athena)
Cost per budget: $0.02/day

Calculation:
- 3 budgets × $0.02/day × 7 days = $0.42/week
```
**AWS Budgets Weekly Cost: $0.42**

---

### 5. CloudWatch (Monitoring)

```
Metrics: ~100 custom metrics
Logs ingestion: ~100 MB/week
Alarms: 5 alarms

Costs:
- Metrics: First 10 free, then $0.30/metric/month
  90 metrics × $0.30 / 4 weeks = $6.75/week
- Log Ingestion: 0.1 GB × $0.50/GB = $0.05/week
- Alarms: First 10 free
```
**CloudWatch Weekly Cost: $6.80**

---

### 6. Data Transfer

```
Data transfer OUT: Minimal (only for downloads)
Estimated: 1 GB/week

Cost:
- First 1 GB/month free
```
**Data Transfer Weekly Cost: $0.00**

---

## 💰 Total Cost Summary

### One Week Sandbox Environment

| Service | Weekly Cost | Monthly Cost (4 weeks) |
|---------|-------------|------------------------|
| **S3 Storage** | $0.17 | $0.68 |
| **Glue Catalog** | $0.00 | $0.00 (free tier) |
| **Glue Crawlers** | $1.54 | $6.16 |
| **Athena Queries** | $0.88 | $3.52 |
| **AWS Budgets** | $0.42 | $1.68 |
| **CloudWatch** | $6.80 | $27.20 |
| **Data Transfer** | $0.00 | $0.00 |
| **Total** | **$9.81** | **$39.24** |

### Cost Optimization Scenarios

#### Minimal Usage (Testing Only)
```
- Run crawlers weekly instead of daily: -$1.32/week
- Reduce Athena queries to 10/day: -$0.70/week
- Disable some CloudWatch metrics: -$5.00/week

Optimized Weekly Cost: $2.79/week (~$11/month)
```

#### Heavy Development Usage
```
- Run crawlers twice daily: +$1.54/week
- 200 Athena queries/day: +$2.64/week
- More CloudWatch monitoring: +$2.00/week

Heavy Weekly Cost: $16.99/week (~$68/month)
```

---

## 📉 Cost Optimization Strategies

### 1. S3 Storage Optimization
```
✅ Enable intelligent tiering for bronze layer
   Savings: 30-50% on storage costs after 90 days

✅ Implement lifecycle policies
   - Bronze: Move to Glacier after 90 days (-68% cost)
   - Silver: Move to Glacier after 180 days
   - Gold: Keep in Standard (frequently accessed)

✅ Compress files before upload
   - Use Parquet/ORC instead of JSON
   Savings: 60-80% storage reduction
```

### 2. Glue Crawler Optimization
```
✅ Schedule crawlers based on data arrival
   - Run only when new data arrives
   - Use event-driven triggers instead of schedule
   Savings: Up to 70% if data arrives 2x/week

✅ Reduce crawler scope
   - Use exclude patterns for unnecessary data
   - Partition data to reduce scan time
   Savings: 30-50% on DPU hours

✅ Adjust DPU allocation
   - Start with 2 DPUs, adjust based on performance
```

### 3. Athena Query Optimization
```
✅ Partition your data
   - By date: execution_date=YYYY-MM-DD
   - By category: provider_type=dentist
   Savings: 50-90% data scanned

✅ Use columnar formats
   - Convert JSON to Parquet
   - Compress with Snappy/GZIP
   Savings: 70-85% less data scanned

✅ Optimize query patterns
   - Use WHERE clauses with partitions
   - Avoid SELECT *
   - Use LIMIT for testing
   Savings: 60-80% on query costs

Example cost reduction:
Before: 350 GB/week scanned = $1.75/week
After optimization: 50 GB/week = $0.25/week
Savings: $1.50/week ($78/year)
```

### 4. CloudWatch Optimization
```
✅ Reduce metric resolution
   - Use 5-minute instead of 1-minute metrics
   Savings: 40-60%

✅ Set log retention
   - 7 days for development
   - 30 days for production
   Savings: 50-70% on log storage

✅ Use metric filters wisely
   - Only create necessary custom metrics
   Savings: Up to $5/week
```

### 5. Development Best Practices
```
✅ Use sampling for development
   - Query small partitions during testing
   - Use LIMIT extensively

✅ Clean up old data
   - Delete test datasets regularly
   - Automate cleanup with lifecycle policies

✅ Use cost allocation tags
   - Tag resources by project/team
   - Track costs per use case

✅ Set up billing alerts
   - Alert at 50%, 80%, 100% of budget
   - Use AWS Cost Anomaly Detection (free)
```

---

## 🎯 Recommended Budget Allocations

### Sandbox/Development (Low Usage)
```
Total Monthly Budget: $25-40
- S3: $2
- Glue: $6
- Athena: $5
- Budgets/Monitoring: $7-27
- Buffer: $5
```

### Production (Medium Usage)
```
Total Monthly Budget: $100-200
- S3: $15-30
- Glue: $25-50
- Athena: $30-60
- Budgets/Monitoring: $20-40
- Buffer: $10-20
```

### Enterprise (High Usage)
```
Total Monthly Budget: $500-1000+
- S3: $100-200
- Glue: $150-300
- Athena: $150-300
- Budgets/Monitoring: $50-100
- Buffer: $50-100
```

---

## 📊 Cost Tracking Dashboard Metrics

Monitor these metrics to control costs:

### Daily Tracking
- [ ] S3 storage growth (GB/day)
- [ ] Number of Athena queries
- [ ] Average data scanned per query
- [ ] Glue crawler runtime

### Weekly Review
- [ ] Total costs vs. budget
- [ ] Cost per data layer
- [ ] Query efficiency (cost per query)
- [ ] Storage optimization opportunities

### Monthly Analysis
- [ ] Cost trends and projections
- [ ] ROI on data lakehouse
- [ ] Optimization wins implemented
- [ ] Budget adjustments needed

---

## 🔔 Cost Alert Thresholds

### Immediate Alerts (Critical)
```
- Daily spend > $10
- Athena query scans > 100 GB in one query
- S3 storage grows > 10 GB in one day
- Glue crawler runs > 1 hour
```

### Warning Alerts
```
- Weekly spend approaches 80% of budget
- Month-to-date spend trending 20% over budget
- Unusual spike in any service (50% increase)
```

---

## 💡 Free Tier Benefits (First 12 Months)

```
AWS Free Tier Includes:
- S3: 5 GB standard storage
- Glue: 1 million objects in catalog (always free)
- Athena: N/A (pay per query)
- CloudWatch: 10 custom metrics, 10 alarms (always free)
- Lambda: 1M requests/month (for orchestration)

Estimated Free Tier Savings: $5-8/month
```

---

## 📈 Growth Projections

### 3-Month Projection
```
Assumptions:
- Data doubles every month
- Query volume increases 50%

Month 1: $39
Month 2: $65
Month 3: $95

Total 3-month: ~$200
```

### Annual Projection (Stable State)
```
With optimization:
- Monthly cost: $50-70
- Annual cost: $600-840

Without optimization:
- Monthly cost: $120-150
- Annual cost: $1,440-1,800

Optimization savings: $600-960/year
```

---

## 🎓 Cost Management Best Practices

### 1. Implement FinOps
- Assign cost ownership to teams
- Review costs weekly
- Implement showback/chargeback

### 2. Automate Cost Optimization
- Use AWS Cost Optimizer
- Implement automated cleanup scripts
- Enable AWS Compute Optimizer

### 3. Regular Audits
- Monthly cost review meetings
- Quarterly architecture reviews
- Annual optimization initiatives

### 4. Documentation
- Document cost allocation
- Track optimization efforts
- Share best practices across teams

---

## Summary

**One Week Sandbox Cost: ~$10**
**One Month Sandbox Cost: ~$40**

With optimizations implemented:
- **Optimized Weekly: ~$3-5**
- **Optimized Monthly: ~$15-25**

**ROI**: Data lakehouse provides significant value for data-driven decisions. The investment of $40-100/month is minimal compared to the insights gained and time saved in data analytics.


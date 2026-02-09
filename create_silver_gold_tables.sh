#!/bin/bash
set -e

# ============================================
# Create Silver & Gold Tables via Athena CLI
# ============================================

REGION="ap-southeast-1"
WORKGROUP="npi-datalake-workgroup"
RESULTS_BUCKET="s3://npi-datalake-athena-results-826997462520/cli-results/"

echo "🏗️  Creating Silver & Gold Tables via Athena CLI"
echo "================================================"
echo ""

# ============================================
# STEP 1: Create Silver Table
# ============================================

echo "1️⃣  Creating Silver Layer (dentists_cleaned)..."
echo "   This will take ~30-60 seconds..."

SILVER_QUERY=$(cat <<'EOF'
CREATE TABLE "npi-datalake_silver".dentists_cleaned
WITH (
  format = 'PARQUET',
  parquet_compression = 'SNAPPY'
) AS
SELECT
  number as npi_number,
  enumeration_type,
  basic.first_name as first_name,
  basic.last_name as last_name,
  basic.middle_name as middle_name,
  basic.credential as credential,
  basic.gender as gender,
  basic.status as status,
  basic.sole_proprietor as sole_proprietor,
  basic.organization_name as organization_name,
  addresses[1].address_1 as address_line1,
  addresses[1].address_2 as address_line2,
  addresses[1].city as city,
  addresses[1].state as state,
  addresses[1].postal_code as postal_code,
  addresses[1].country_code as country_code,
  addresses[1].telephone_number as phone,
  addresses[1].fax_number as fax,
  taxonomies[1].code as taxonomy_code,
  taxonomies[1].desc as specialty,
  taxonomies[1].license as license_number,
  taxonomies[1].state as license_state,
  CAST(execution_date as DATE) as execution_date,
  CAST(FROM_ISO8601_TIMESTAMP(basic.last_updated) as TIMESTAMP) as last_updated
FROM "npi-datalake_bronze".npi_dentists
WHERE basic.status = 'A'
EOF
)

# Start silver table creation
SILVER_EXEC_ID=$(aws athena start-query-execution \
  --query-string "$SILVER_QUERY" \
  --result-configuration "OutputLocation=${RESULTS_BUCKET}" \
  --work-group "$WORKGROUP" \
  --region "$REGION" \
  --query 'QueryExecutionId' \
  --output text)

echo "   ✅ Query submitted: $SILVER_EXEC_ID"

# Wait for silver table to complete
echo "   ⏳ Waiting for silver table creation..."
while true; do
  STATUS=$(aws athena get-query-execution \
    --query-execution-id "$SILVER_EXEC_ID" \
    --region "$REGION" \
    --query 'QueryExecution.Status.State' \
    --output text)
  
  if [ "$STATUS" = "SUCCEEDED" ]; then
    echo "   ✅ Silver table created successfully!"
    break
  elif [ "$STATUS" = "FAILED" ] || [ "$STATUS" = "CANCELLED" ]; then
    echo "   ❌ Silver table creation failed!"
    aws athena get-query-execution \
      --query-execution-id "$SILVER_EXEC_ID" \
      --region "$REGION" \
      --query 'QueryExecution.Status.StateChangeReason'
    exit 1
  fi
  
  echo "   ... still running (status: $STATUS)"
  sleep 5
done

echo ""

# ============================================
# STEP 2: Create Gold Table
# ============================================

echo "2️⃣  Creating Gold Layer (dentists_by_location)..."
echo "   This will take ~10-20 seconds..."

GOLD_QUERY=$(cat <<'EOF'
CREATE TABLE "npi-datalake_gold".dentists_by_location
WITH (
  format = 'PARQUET',
  parquet_compression = 'SNAPPY'
) AS
SELECT
  state,
  city,
  COUNT(*) as total_dentists,
  COUNT(DISTINCT npi_number) as unique_dentists,
  COUNT(CASE WHEN gender = 'M' THEN 1 END) as male_dentists,
  COUNT(CASE WHEN gender = 'F' THEN 1 END) as female_dentists,
  COUNT(CASE WHEN sole_proprietor = 'Y' THEN 1 END) as sole_proprietors,
  ARRAY_AGG(DISTINCT specialty) as specialties,
  MAX(last_updated) as most_recent_update,
  MAX(execution_date) as last_ingestion_date
FROM "npi-datalake_silver".dentists_cleaned
GROUP BY state, city
ORDER BY total_dentists DESC
EOF
)

# Start gold table creation
GOLD_EXEC_ID=$(aws athena start-query-execution \
  --query-string "$GOLD_QUERY" \
  --result-configuration "OutputLocation=${RESULTS_BUCKET}" \
  --work-group "$WORKGROUP" \
  --region "$REGION" \
  --query 'QueryExecutionId' \
  --output text)

echo "   ✅ Query submitted: $GOLD_EXEC_ID"

# Wait for gold table to complete
echo "   ⏳ Waiting for gold table creation..."
while true; do
  STATUS=$(aws athena get-query-execution \
    --query-execution-id "$GOLD_EXEC_ID" \
    --region "$REGION" \
    --query 'QueryExecution.Status.State' \
    --output text)
  
  if [ "$STATUS" = "SUCCEEDED" ]; then
    echo "   ✅ Gold table created successfully!"
    break
  elif [ "$STATUS" = "FAILED" ] || [ "$STATUS" = "CANCELLED" ]; then
    echo "   ❌ Gold table creation failed!"
    aws athena get-query-execution \
      --query-execution-id "$GOLD_EXEC_ID" \
      --region "$REGION" \
      --query 'QueryExecution.Status.StateChangeReason'
    exit 1
  fi
  
  echo "   ... still running (status: $STATUS)"
  sleep 5
done

echo ""
echo "================================================"
echo "✅ SUCCESS! Silver & Gold tables created!"
echo "================================================"
echo ""

# ============================================
# STEP 3: Verify the tables
# ============================================

echo "3️⃣  Verifying tables..."
echo ""

# Count records in silver
echo "📊 Counting records in Silver layer..."
VERIFY_SILVER=$(cat <<'EOF'
SELECT COUNT(*) as total_records FROM "npi-datalake_silver".dentists_cleaned
EOF
)

VERIFY_SILVER_EXEC_ID=$(aws athena start-query-execution \
  --query-string "$VERIFY_SILVER" \
  --result-configuration "OutputLocation=${RESULTS_BUCKET}" \
  --work-group "$WORKGROUP" \
  --region "$REGION" \
  --query 'QueryExecutionId' \
  --output text)

sleep 5

aws athena get-query-results \
  --query-execution-id "$VERIFY_SILVER_EXEC_ID" \
  --region "$REGION" \
  --query 'ResultSet.Rows[1].Data[0].VarCharValue' \
  --output text | while read count; do
  echo "   Silver: $count records"
done

# Count records in gold
echo ""
echo "📊 Counting records in Gold layer..."
VERIFY_GOLD=$(cat <<'EOF'
SELECT COUNT(*) as total_cities FROM "npi-datalake_gold".dentists_by_location
EOF
)

VERIFY_GOLD_EXEC_ID=$(aws athena start-query-execution \
  --query-string "$VERIFY_GOLD" \
  --result-configuration "OutputLocation=${RESULTS_BUCKET}" \
  --work-group "$WORKGROUP" \
  --region "$REGION" \
  --query 'QueryExecutionId' \
  --output text)

sleep 5

aws athena get-query-results \
  --query-execution-id "$VERIFY_GOLD_EXEC_ID" \
  --region "$REGION" \
  --query 'ResultSet.Rows[1].Data[0].VarCharValue' \
  --output text | while read count; do
  echo "   Gold: $count unique locations"
done

echo ""
echo "================================================"
echo "🎉 Lakehouse layers are ready!"
echo "================================================"
echo ""
echo "📂 Data Files:"
echo "   Bronze: s3://npi-datalake-bronze-826997462520/npi_dentists/"
echo "   Silver: s3://npi-datalake-silver-826997462520/"
echo "   Gold:   s3://npi-datalake-gold-826997462520/"
echo ""
echo "📊 Next Steps:"
echo "   1. Query silver layer for clean data"
echo "   2. Query gold layer for analytics"
echo "   3. Run verify_lakehouse.sql for detailed checks"
echo "   4. Deploy Step Functions for automation"
echo ""


-- ============================================
-- VERIFY LAKEHOUSE LAYERS
-- Run these queries in Athena to verify your data pipeline
-- ============================================

-- 1. Bronze Layer: Raw data count
SELECT 
    COUNT(*) as total_records,
    COUNT(DISTINCT number) as unique_dentists,
    execution_date
FROM "npi-datalake_bronze".npi_dentists
GROUP BY execution_date
ORDER BY execution_date DESC;

-- 2. Silver Layer: Cleaned data count
SELECT 
    COUNT(*) as total_records,
    COUNT(DISTINCT npi_number) as unique_dentists,
    COUNT(CASE WHEN status = 'A' THEN 1 END) as active_dentists,
    COUNT(CASE WHEN gender = 'M' THEN 1 END) as male,
    COUNT(CASE WHEN gender = 'F' THEN 1 END) as female
FROM "npi-datalake_silver".dentists_cleaned;

-- 3. Gold Layer: Top 10 cities by dentist count
SELECT 
    state,
    city,
    total_dentists,
    male_dentists,
    female_dentists,
    sole_proprietors
FROM "npi-datalake_gold".dentists_by_location
ORDER BY total_dentists DESC
LIMIT 10;

-- 4. Data Quality Check: Compare counts across layers
SELECT 
    'Bronze' as layer,
    COUNT(*) as record_count
FROM "npi-datalake_bronze".npi_dentists

UNION ALL

SELECT 
    'Silver' as layer,
    COUNT(*) as record_count
FROM "npi-datalake_silver".dentists_cleaned

UNION ALL

SELECT 
    'Gold' as layer,
    COUNT(*) as record_count
FROM "npi-datalake_gold".dentists_by_location;

-- 5. Storage Size Check
SELECT 
    '$path' as file_path,
    COUNT(*) as records
FROM "npi-datalake_silver".dentists_cleaned
GROUP BY '$path';


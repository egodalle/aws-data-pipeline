#!/usr/bin/env python3
"""
EC2/ECS/Fargate Script for NPI Dentist Data Pipeline
No time limits - can run as long as needed
"""
import json
import os
import sys
import time
import requests
import boto3
from datetime import datetime
from requests.adapters import HTTPAdapter
from requests.packages.urllib3.util.retry import Retry

# --- CONFIG ---
s3 = boto3.client("s3")
NPI_API_URL = "https://npiregistry.cms.hhs.gov/api/"
TAXONOMY_DENTIST_CODE = "1223D0001X"
TAXONOMY_DENTIST_DESC = "Dentist"
LIMIT = 200  # max per API request
MAX_RETRIES = 5  # retries per API request
S3_CHUNK_SIZE = 1000  # write every 1000 records to S3

# --- Helper: requests session with retry ---
def requests_session(retries=MAX_RETRIES, backoff=1):
    session = requests.Session()
    retry_strategy = Retry(
        total=retries,
        backoff_factor=backoff,
        status_forcelist=[429, 500, 502, 503, 504],
        allowed_methods=["GET"]
    )
    adapter = HTTPAdapter(max_retries=retry_strategy)
    session.mount("https://", adapter)
    session.mount("http://", adapter)
    return session

# --- Fetch dentists ---
def fetch_all_dentists():
    all_results = []
    skip = 0
    session = requests_session()

    while True:
        params = {
            "taxonomy_code": TAXONOMY_DENTIST_CODE,
            "taxonomy_description": TAXONOMY_DENTIST_DESC,
            "limit": LIMIT,
            "skip": skip,
            "version": "2.1"
        }

        try:
            print(f"Fetching batch: skip={skip}")
            response = session.get(NPI_API_URL, params=params, timeout=30)
            response.raise_for_status()
            data = response.json()
        except Exception as e:
            print(f"⚠️ Error fetching data at skip={skip}: {e}")
            time.sleep(2)
            continue

        batch_results = data.get("results", [])
        if not batch_results:
            print("No more records returned by API.")
            break

        all_results.extend(batch_results)
        print(f"Fetched {len(batch_results)} records (total={len(all_results)})")
        skip += LIMIT

        # Optional: Write incrementally to S3 to save progress
        if len(all_results) % 10000 == 0:
            print(f"📊 Progress: {len(all_results)} records fetched so far...")

    return all_results

# --- Upload in chunks to S3 ---
def upload_to_s3(dentists, bucket, prefix):
    execution_date = datetime.utcnow().strftime("%Y-%m-%d")
    for i in range(0, len(dentists), S3_CHUNK_SIZE):
        chunk = dentists[i:i+S3_CHUNK_SIZE]
        s3_key = f"{prefix}/execution_date={execution_date}/dentists_part{i//S3_CHUNK_SIZE + 1}.json"
        s3.put_object(
            Bucket=bucket,
            Key=s3_key,
            Body=json.dumps(chunk),
            ContentType="application/json"
        )
        print(f"✅ Uploaded {len(chunk)} records to s3://{bucket}/{s3_key}")

# --- Main Function ---
def main():
    bucket = os.environ.get("S3_BUCKET")
    prefix = os.environ.get("S3_PREFIX", "raw/npi_dentists")

    if not bucket:
        print("❌ Error: S3_BUCKET environment variable not set")
        sys.exit(1)

    print(f"🚀 Starting NPI Dentist Data Pipeline")
    print(f"   Target: s3://{bucket}/{prefix}/")
    print(f"   Started at: {datetime.utcnow()}")

    start_time = time.time()
    dentists = fetch_all_dentists()
    fetch_duration = time.time() - start_time

    if not dentists:
        print("⚠️ No dentists fetched.")
        sys.exit(0)

    print(f"\n📊 Fetch Complete:")
    print(f"   Records: {len(dentists):,}")
    print(f"   Duration: {fetch_duration/60:.2f} minutes")

    print(f"\n📤 Uploading to S3...")
    upload_to_s3(dentists, bucket, prefix)

    total_duration = time.time() - start_time
    print(f"\n✅ Pipeline Complete!")
    print(f"   Total Duration: {total_duration/60:.2f} minutes")
    print(f"   Records: {len(dentists):,}")
    print(f"   Location: s3://{bucket}/{prefix}/execution_date={datetime.utcnow().strftime('%Y-%m-%d')}/")

if __name__ == "__main__":
    main()


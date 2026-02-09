import json
import os
import time
import requests
import boto3
from datetime import datetime
from requests.adapters import HTTPAdapter
from requests.packages.urllib3.util.retry import Retry

# --- CONFIG ---
s3 = boto3.client("s3")
lambda_client = boto3.client("lambda")
NPI_API_URL = "https://npiregistry.cms.hhs.gov/api/"
TAXONOMY_DENTIST_CODE = "1223D0001X"
TAXONOMY_DENTIST_DESC = "Dentist"
LIMIT = 200  # max per API request
MAX_RETRIES = 5  # retries per API request
BATCH_SIZE = 5000  # records per Lambda invocation (25 API calls)
MAX_LAMBDA_RUNTIME = 13 * 60  # 13 minutes (leave 2 min buffer)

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

# --- Fetch dentists with pagination ---
def fetch_dentists_batch(start_skip, max_records):
    """
    Fetch up to max_records starting from start_skip position.
    Returns (records, next_skip, has_more)
    """
    all_results = []
    skip = start_skip
    session = requests_session()
    start_time = time.time()

    while len(all_results) < max_records:
        # Check if we're approaching Lambda timeout
        elapsed = time.time() - start_time
        if elapsed > MAX_LAMBDA_RUNTIME:
            print(f"⏰ Approaching timeout, stopping early at {len(all_results)} records")
            break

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
            return all_results, skip, False

        all_results.extend(batch_results)
        print(f"Fetched {len(batch_results)} records (total={len(all_results)})")
        skip += LIMIT

    # Determine if there are more records
    has_more = len(all_results) >= max_records
    return all_results, skip, has_more

# --- Upload to S3 ---
def upload_to_s3(dentists, bucket, prefix, batch_number):
    execution_date = datetime.utcnow().strftime("%Y-%m-%d")
    s3_key = f"{prefix}/execution_date={execution_date}/dentists_batch_{batch_number}.json"
    s3.put_object(
        Bucket=bucket,
        Key=s3_key,
        Body=json.dumps(dentists),
        ContentType="application/json"
    )
    print(f"✅ Uploaded {len(dentists)} records to s3://{bucket}/{s3_key}")
    return s3_key

# --- Invoke next Lambda (recursive) ---
def invoke_next_batch(function_name, bucket, prefix, next_skip, batch_number):
    """Asynchronously invoke the same Lambda for the next batch"""
    payload = {
        "skip": next_skip,
        "batch_number": batch_number,
        "bucket": bucket,
        "prefix": prefix
    }
    
    lambda_client.invoke(
        FunctionName=function_name,
        InvocationType='Event',  # Async invocation
        Payload=json.dumps(payload)
    )
    print(f"🚀 Invoked next Lambda batch starting at skip={next_skip}")

# --- Lambda Handler ---
def lambda_handler(event, context):
    """
    Event structure:
    {
        "skip": 0,              # Starting position (optional, default 0)
        "batch_number": 1,      # Batch counter (optional, default 1)
        "bucket": "my-bucket",  # S3 bucket (optional, uses env var)
        "prefix": "raw/npi"     # S3 prefix (optional, uses env var)
    }
    """
    # Get parameters
    start_skip = event.get("skip", 0)
    batch_number = event.get("batch_number", 1)
    bucket = event.get("bucket") or os.environ.get("S3_BUCKET")
    prefix = event.get("prefix") or os.environ.get("S3_PREFIX", "raw/npi_dentists")
    function_name = context.function_name

    print(f"📊 Processing batch #{batch_number}, starting at skip={start_skip}")

    # Fetch this batch
    dentists, next_skip, has_more = fetch_dentists_batch(start_skip, BATCH_SIZE)

    if not dentists:
        print("⚠️ No dentists fetched in this batch.")
        return {
            "statusCode": 200,
            "message": "No records found",
            "batch_number": batch_number
        }

    # Upload to S3
    s3_key = upload_to_s3(dentists, bucket, prefix, batch_number)

    # If there are more records, invoke next Lambda
    if has_more:
        invoke_next_batch(function_name, bucket, prefix, next_skip, batch_number + 1)
        message = f"Batch {batch_number} completed. More batches queued."
    else:
        message = f"Batch {batch_number} completed. All records processed! 🎉"

    return {
        "statusCode": 200,
        "message": message,
        "batch_number": batch_number,
        "records_in_batch": len(dentists),
        "next_skip": next_skip if has_more else None,
        "s3_key": s3_key
    }


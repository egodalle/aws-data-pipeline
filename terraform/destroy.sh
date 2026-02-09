#!/bin/bash

###############################################################################
# AWS Data Lakehouse Terraform Destroy Script
# ⚠️  WARNING: This will DELETE all infrastructure and DATA
###############################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

# Warning banner
echo -e "${RED}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                                                            ║"
echo "║                    ⚠️  DANGER ZONE ⚠️                      ║"
echo "║                                                            ║"
echo "║  This will PERMANENTLY DELETE all infrastructure and data ║"
echo "║                                                            ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Show what will be destroyed
echo ""
print_warning "The following resources will be DESTROYED:"
echo ""
terraform show -json | jq -r '.values.root_module.resources[].address' 2>/dev/null || terraform state list
echo ""

# Backup reminder
print_warning "Before destroying, ensure you have:"
echo "  1. Backed up all important data from S3 buckets"
echo "  2. Exported any important Athena queries"
echo "  3. Documented Glue catalog schemas"
echo "  4. Saved any custom configurations"
echo ""

# First confirmation
read -p "Have you backed up all important data? (yes/no): " backup_confirm
if [ "$backup_confirm" != "yes" ]; then
    print_error "Destruction cancelled - please backup your data first"
    exit 1
fi

# Show S3 buckets and data
echo ""
print_warning "Checking S3 buckets for data..."
BRONZE_BUCKET=$(terraform output -raw bronze_bucket_name 2>/dev/null)
if [ ! -z "$BRONZE_BUCKET" ]; then
    BRONZE_SIZE=$(aws s3 ls s3://$BRONZE_BUCKET --recursive --summarize | grep "Total Size" | awk '{print $3}')
    echo "  Bronze bucket: $BRONZE_SIZE bytes"
fi

# Second confirmation with bucket name
echo ""
print_warning "Type the project name to confirm destruction"
PROJECT_NAME=$(terraform output -raw project_name 2>/dev/null || echo "npi-datalake")
read -p "Enter project name ($PROJECT_NAME): " confirm_name

if [ "$confirm_name" != "$PROJECT_NAME" ]; then
    print_error "Project name mismatch - destruction cancelled"
    exit 1
fi

# Third confirmation - type DELETE
echo ""
print_error "Final confirmation: Type 'DELETE' in capital letters to proceed"
read -p "Type DELETE: " final_confirm

if [ "$final_confirm" != "DELETE" ]; then
    print_error "Destruction cancelled"
    exit 1
fi

# Empty S3 buckets first (required before deletion)
echo ""
print_warning "Emptying S3 buckets..."

empty_bucket() {
    local bucket=$1
    if [ ! -z "$bucket" ]; then
        echo "  Emptying $bucket..."
        aws s3 rm s3://$bucket --recursive 2>/dev/null || true
        # Delete all versions if versioning is enabled
        aws s3api delete-objects --bucket $bucket \
            --delete "$(aws s3api list-object-versions --bucket $bucket \
            --output=json --query='{Objects: Versions[].{Key:Key,VersionId:VersionId}}')" \
            2>/dev/null || true
    fi
}

BRONZE_BUCKET=$(terraform output -raw bronze_bucket_name 2>/dev/null)
SILVER_BUCKET=$(terraform output -raw silver_bucket_name 2>/dev/null)
GOLD_BUCKET=$(terraform output -raw gold_bucket_name 2>/dev/null)
ATHENA_BUCKET=$(terraform output -raw athena_results_bucket_name 2>/dev/null)

empty_bucket "$BRONZE_BUCKET"
empty_bucket "$SILVER_BUCKET"
empty_bucket "$GOLD_BUCKET"
empty_bucket "$ATHENA_BUCKET"

print_success "S3 buckets emptied"

# Destroy infrastructure
echo ""
print_warning "Destroying infrastructure..."
terraform destroy -auto-approve

if [ $? -eq 0 ]; then
    print_success "Infrastructure destroyed successfully"
    echo ""
    print_warning "Cleanup complete. Remember to:"
    echo "  1. Check AWS Console to verify all resources are deleted"
    echo "  2. Review Cost Explorer for any remaining charges"
    echo "  3. Delete any manual backups you no longer need"
else
    print_error "Destruction failed - some resources may still exist"
    echo "Check AWS Console and run 'terraform destroy' again if needed"
    exit 1
fi


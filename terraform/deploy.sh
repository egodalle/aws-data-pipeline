#!/bin/bash

###############################################################################
# AWS Data Lakehouse Terraform Deployment Script
# This script automates the deployment of the data lakehouse infrastructure
###############################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
print_header() {
    echo -e "\n${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"
    
    # Check Terraform
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed"
        echo "Install with: brew install terraform"
        exit 1
    fi
    print_success "Terraform installed: $(terraform version | head -n1)"
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        echo "Install with: brew install awscli"
        exit 1
    fi
    print_success "AWS CLI installed: $(aws --version)"
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials not configured"
        echo "Configure with: aws configure"
        exit 1
    fi
    ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
    ACCOUNT_ARN=$(aws sts get-caller-identity --query Arn --output text)
    print_success "AWS credentials configured"
    print_info "Account ID: $ACCOUNT_ID"
    print_info "User/Role: $ACCOUNT_ARN"
}

# Check if terraform.tfvars exists
check_tfvars() {
    print_header "Checking Configuration"
    
    if [ ! -f "terraform.tfvars" ]; then
        print_warning "terraform.tfvars not found"
        print_info "Creating from example..."
        cp terraform.tfvars.example terraform.tfvars
        print_warning "Please edit terraform.tfvars with your settings before continuing"
        print_info "Required changes:"
        echo "  - budget_alert_emails: Add your email addresses"
        echo "  - project_name: Set your project name"
        echo "  - monthly_budget_limit: Set your budget"
        echo ""
        read -p "Press Enter after editing terraform.tfvars..."
    else
        print_success "terraform.tfvars found"
    fi
    
    # Validate email is not the example
    if grep -q "your-email@example.com" terraform.tfvars; then
        print_error "Please update budget_alert_emails in terraform.tfvars"
        print_info "Edit terraform.tfvars and replace 'your-email@example.com'"
        exit 1
    fi
    print_success "Configuration validated"
}

# Initialize Terraform
init_terraform() {
    print_header "Initializing Terraform"
    
    terraform init
    
    if [ $? -eq 0 ]; then
        print_success "Terraform initialized successfully"
    else
        print_error "Terraform initialization failed"
        exit 1
    fi
}

# Validate Terraform configuration
validate_terraform() {
    print_header "Validating Terraform Configuration"
    
    terraform validate
    
    if [ $? -eq 0 ]; then
        print_success "Configuration is valid"
    else
        print_error "Configuration validation failed"
        exit 1
    fi
}

# Show Terraform plan
show_plan() {
    print_header "Generating Terraform Plan"
    
    terraform plan -out=tfplan
    
    if [ $? -eq 0 ]; then
        print_success "Plan generated successfully"
    else
        print_error "Plan generation failed"
        exit 1
    fi
}

# Apply Terraform
apply_terraform() {
    print_header "Deploying Infrastructure"
    
    print_warning "This will create AWS resources that may incur costs"
    print_info "Estimated cost: ~$10/week for sandbox environment"
    print_info "See cost_estimation.md for detailed breakdown"
    echo ""
    
    read -p "Do you want to proceed with deployment? (yes/no): " confirm
    
    if [ "$confirm" != "yes" ]; then
        print_info "Deployment cancelled"
        exit 0
    fi
    
    terraform apply tfplan
    
    if [ $? -eq 0 ]; then
        print_success "Infrastructure deployed successfully!"
    else
        print_error "Deployment failed"
        exit 1
    fi
}

# Show outputs and next steps
show_outputs() {
    print_header "Deployment Complete! 🎉"
    
    echo ""
    print_info "Your data lakehouse infrastructure is ready!"
    echo ""
    
    # Get outputs
    BRONZE_BUCKET=$(terraform output -raw bronze_bucket_name 2>/dev/null)
    SILVER_BUCKET=$(terraform output -raw silver_bucket_name 2>/dev/null)
    GOLD_BUCKET=$(terraform output -raw gold_bucket_name 2>/dev/null)
    ATHENA_WORKGROUP=$(terraform output -raw athena_workgroup_name 2>/dev/null)
    
    print_success "Resources Created:"
    echo "  📦 Bronze Bucket: $BRONZE_BUCKET"
    echo "  📦 Silver Bucket: $SILVER_BUCKET"
    echo "  📦 Gold Bucket: $GOLD_BUCKET"
    echo "  🔍 Athena Workgroup: $ATHENA_WORKGROUP"
    echo ""
    
    print_info "Next Steps:"
    echo ""
    echo "1. Upload data to bronze layer:"
    echo "   aws s3 cp your-data.json s3://$BRONZE_BUCKET/data/"
    echo ""
    echo "2. Run Glue crawler:"
    echo "   aws glue start-crawler --name $(terraform output -raw glue_crawler_bronze 2>/dev/null)"
    echo ""
    echo "3. Query with Athena:"
    echo "   open $(terraform output -raw athena_console_url 2>/dev/null)"
    echo ""
    echo "4. Monitor costs:"
    echo "   aws budgets describe-budgets --account-id $ACCOUNT_ID"
    echo ""
    
    print_warning "Important Reminders:"
    echo "  - Check your email to confirm SNS budget alert subscription"
    echo "  - Monitor costs daily in AWS Cost Explorer"
    echo "  - Review cost_estimation.md for optimization tips"
    echo ""
    
    print_success "View all outputs with: terraform output"
}

# Main execution
main() {
    print_header "AWS Data Lakehouse Deployment"
    
    check_prerequisites
    check_tfvars
    init_terraform
    validate_terraform
    show_plan
    apply_terraform
    show_outputs
    
    print_header "Deployment Script Complete"
    print_success "Happy Data Engineering! 🚀"
}

# Run main function
main


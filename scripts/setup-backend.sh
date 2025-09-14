#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
PROJECT_NAME="multi-env-app"
AWS_REGION="us-east-1"
ENVIRONMENTS=("dev" "staging" "prod")

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if AWS CLI is installed and configured
check_aws_cli() {
    print_status "Checking AWS CLI configuration..."
    
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS CLI is not configured. Please run 'aws configure' first."
        exit 1
    fi
    
    print_success "AWS CLI is properly configured"
}

# Function to create S3 bucket for Terraform state
create_s3_bucket() {
    local env=$1
    local bucket_name="${PROJECT_NAME}-terraform-state-${env}"
    
    print_status "Creating S3 bucket: ${bucket_name}"
    
    # Check if bucket already exists
    if aws s3api head-bucket --bucket "${bucket_name}" 2>/dev/null; then
        print_warning "S3 bucket ${bucket_name} already exists"
        return 0
    fi
    
    # Create bucket
    if [ "${AWS_REGION}" = "us-east-1" ]; then
        aws s3api create-bucket --bucket "${bucket_name}" --region "${AWS_REGION}"
    else
        aws s3api create-bucket --bucket "${bucket_name}" --region "${AWS_REGION}" \
            --create-bucket-configuration LocationConstraint="${AWS_REGION}"
    fi
    
    # Enable versioning
    aws s3api put-bucket-versioning --bucket "${bucket_name}" \
        --versioning-configuration Status=Enabled
    
    # Enable server-side encryption
    aws s3api put-bucket-encryption --bucket "${bucket_name}" \
        --server-side-encryption-configuration '{
            "Rules": [
                {
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }
            ]
        }'
    
    # Block public access
    aws s3api put-public-access-block --bucket "${bucket_name}" \
        --public-access-block-configuration \
        BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
    
    print_success "S3 bucket ${bucket_name} created successfully"
}

# Function to create DynamoDB table for state locking
create_dynamodb_table() {
    local env=$1
    local table_name="${PROJECT_NAME}-terraform-locks-${env}"
    
    print_status "Creating DynamoDB table: ${table_name}"
    
    # Check if table already exists
    if aws dynamodb describe-table --table-name "${table_name}" &>/dev/null; then
        print_warning "DynamoDB table ${table_name} already exists"
        return 0
    fi
    
    # Create table
    aws dynamodb create-table \
        --table-name "${table_name}" \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
        --region "${AWS_REGION}"
    
    # Wait for table to be active
    print_status "Waiting for DynamoDB table to be active..."
    aws dynamodb wait table-exists --table-name "${table_name}" --region "${AWS_REGION}"
    
    print_success "DynamoDB table ${table_name} created successfully"
}

# Function to setup backend for a specific environment
setup_environment_backend() {
    local env=$1
    
    print_status "Setting up backend for environment: ${env}"
    
    create_s3_bucket "${env}"
    create_dynamodb_table "${env}"
    
    print_success "Backend setup completed for environment: ${env}"
}

# Main function
main() {
    echo "=========================================="
    echo "  Terraform Backend Setup Script"
    echo "=========================================="
    echo ""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --project-name)
                PROJECT_NAME="$2"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --environment)
                ENVIRONMENTS=("$2")
                shift 2
                ;;
            --help)
                echo "Usage: $0 [OPTIONS]"
                echo ""
                echo "Options:"
                echo "  --project-name NAME    Project name (default: multi-env-app)"
                echo "  --region REGION        AWS region (default: us-east-1)"
                echo "  --environment ENV      Single environment to setup (default: all)"
                echo "  --help                 Show this help message"
                echo ""
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done
    
    print_status "Project Name: ${PROJECT_NAME}"
    print_status "AWS Region: ${AWS_REGION}"
    print_status "Environments: ${ENVIRONMENTS[*]}"
    echo ""
    
    # Check prerequisites
    check_aws_cli
    
    # Setup backend for each environment
    for env in "${ENVIRONMENTS[@]}"; do
        setup_environment_backend "${env}"
        echo ""
    done
    
    print_success "All backend resources have been created successfully!"
    echo ""
    echo "Next steps:"
    echo "1. Review the backend configuration in environments/*/backend.tf"
    echo "2. Run 'terraform init' in each environment directory"
    echo "3. Run './scripts/deploy.sh <environment>' to deploy infrastructure"
    echo ""
}

# Run main function
main "$@"

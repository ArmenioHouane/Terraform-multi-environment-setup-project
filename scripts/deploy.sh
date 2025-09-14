#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
ENVIRONMENT=""
ACTION="apply"
AUTO_APPROVE=false
DESTROY=false
PLAN_ONLY=false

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

# Function to show usage
show_usage() {
    echo "Usage: $0 <environment> [OPTIONS]"
    echo ""
    echo "Arguments:"
    echo "  environment            Environment to deploy (dev, staging, prod)"
    echo ""
    echo "Options:"
    echo "  --plan                 Only run terraform plan"
    echo "  --destroy              Destroy infrastructure"
    echo "  --auto-approve         Skip interactive approval"
    echo "  --help                 Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 dev                 Deploy to dev environment"
    echo "  $0 prod --plan         Plan deployment to prod environment"
    echo "  $0 staging --destroy   Destroy staging environment"
    echo ""
}

# Function to validate environment
validate_environment() {
    local env=$1
    local valid_envs=("dev" "staging" "prod")
    
    if [[ ! " ${valid_envs[@]} " =~ " ${env} " ]]; then
        print_error "Invalid environment: ${env}"
        print_error "Valid environments: ${valid_envs[*]}"
        exit 1
    fi
    
    if [[ ! -d "environments/${env}" ]]; then
        print_error "Environment directory not found: environments/${env}"
        exit 1
    fi
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    # Check if AWS CLI is installed and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS CLI is not configured. Please run 'aws configure' first."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Function to initialize Terraform
terraform_init() {
    local env=$1
    
    print_status "Initializing Terraform for environment: ${env}"
    
    cd "environments/${env}"
    
    # Copy main terraform files
    cp ../../main.tf .
    cp ../../variables.tf .
    cp ../../outputs.tf .
    
    # Initialize terraform
    terraform init -upgrade
    
    print_success "Terraform initialized successfully"
}

# Function to validate Terraform configuration
terraform_validate() {
    print_status "Validating Terraform configuration..."
    
    terraform validate
    
    print_success "Terraform configuration is valid"
}

# Function to run terraform plan
terraform_plan() {
    local env=$1
    
    print_status "Running Terraform plan for environment: ${env}"
    
    terraform plan -var-file="terraform.tfvars" -out="tfplan"
    
    print_success "Terraform plan completed"
}

# Function to run terraform apply
terraform_apply() {
    local env=$1
    
    print_status "Applying Terraform configuration for environment: ${env}"
    
    if [[ "${AUTO_APPROVE}" == "true" ]]; then
        terraform apply -auto-approve "tfplan"
    else
        terraform apply "tfplan"
    fi
    
    print_success "Terraform apply completed successfully"
}

# Function to run terraform destroy
terraform_destroy() {
    local env=$1
    
    print_warning "This will destroy all infrastructure in environment: ${env}"
    
    if [[ "${AUTO_APPROVE}" == "false" ]]; then
        read -p "Are you sure you want to continue? (yes/no): " confirm
        if [[ "${confirm}" != "yes" ]]; then
            print_status "Deployment cancelled"
            exit 0
        fi
    fi
    
    print_status "Destroying infrastructure for environment: ${env}"
    
    if [[ "${AUTO_APPROVE}" == "true" ]]; then
        terraform destroy -var-file="terraform.tfvars" -auto-approve
    else
        terraform destroy -var-file="terraform.tfvars"
    fi
    
    print_success "Infrastructure destroyed successfully"
}

# Function to show deployment summary
show_summary() {
    local env=$1
    
    echo ""
    echo "=========================================="
    echo "  Deployment Summary"
    echo "=========================================="
    echo "Environment: ${env}"
    echo "Action: ${ACTION}"
    echo ""
    
    if [[ "${ACTION}" == "apply" && "${PLAN_ONLY}" == "false" ]]; then
        print_status "Getting deployment outputs..."
        terraform output
        echo ""
        
        # Get ALB DNS name if available
        if terraform output load_balancer_dns_name &>/dev/null; then
            local alb_dns=$(terraform output -raw load_balancer_dns_name)
            print_success "Application URL: http://${alb_dns}"
        fi
    fi
}

# Function to cleanup temporary files
cleanup() {
    print_status "Cleaning up temporary files..."
    
    # Remove copied files
    rm -f main.tf variables.tf outputs.tf
    
    # Remove plan file
    rm -f tfplan
    
    cd - > /dev/null
}

# Main function
main() {
    echo "=========================================="
    echo "  Terraform Deployment Script"
    echo "=========================================="
    echo ""
    
    # Parse command line arguments
    if [[ $# -eq 0 ]]; then
        show_usage
        exit 1
    fi
    
    ENVIRONMENT=$1
    shift
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --plan)
                PLAN_ONLY=true
                shift
                ;;
            --destroy)
                DESTROY=true
                ACTION="destroy"
                shift
                ;;
            --auto-approve)
                AUTO_APPROVE=true
                shift
                ;;
            --help)
                show_usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    # Validate inputs
    validate_environment "${ENVIRONMENT}"
    
    print_status "Environment: ${ENVIRONMENT}"
    print_status "Action: ${ACTION}"
    print_status "Plan Only: ${PLAN_ONLY}"
    print_status "Auto Approve: ${AUTO_APPROVE}"
    echo ""
    
    # Set trap for cleanup
    trap cleanup EXIT
    
    # Check prerequisites
    check_prerequisites
    
    # Initialize Terraform
    terraform_init "${ENVIRONMENT}"
    
    # Validate configuration
    terraform_validate
    
    # Execute based on action
    if [[ "${DESTROY}" == "true" ]]; then
        terraform_destroy "${ENVIRONMENT}"
    else
        terraform_plan "${ENVIRONMENT}"
        
        if [[ "${PLAN_ONLY}" == "false" ]]; then
            terraform_apply "${ENVIRONMENT}"
        fi
    fi
    
    # Show summary
    show_summary "${ENVIRONMENT}"
    
    print_success "Deployment script completed successfully!"
}

# Run main function
main "$@"

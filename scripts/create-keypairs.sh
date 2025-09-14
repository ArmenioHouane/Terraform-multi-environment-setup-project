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
KEY_DIR="./keys"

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
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --project-name NAME    Project name (default: multi-env-app)"
    echo "  --region REGION        AWS region (default: us-east-1)"
    echo "  --environment ENV      Single environment to setup (default: all)"
    echo "  --key-dir DIR          Directory to store keys (default: ./keys)"
    echo "  --help                 Show this help message"
    echo ""
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if AWS CLI is installed and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS CLI is not configured. Please run 'aws configure' first."
        exit 1
    fi
    
    # Check if ssh-keygen is available
    if ! command -v ssh-keygen &> /dev/null; then
        print_error "ssh-keygen is not available. Please install OpenSSH client."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Function to create key directory
create_key_directory() {
    if [[ ! -d "${KEY_DIR}" ]]; then
        print_status "Creating key directory: ${KEY_DIR}"
        mkdir -p "${KEY_DIR}"
        chmod 700 "${KEY_DIR}"
    fi
}

# Function to generate SSH key pair
generate_ssh_key() {
    local env=$1
    local key_name="${env}-keypair"
    local private_key_file="${KEY_DIR}/${key_name}.pem"
    local public_key_file="${KEY_DIR}/${key_name}.pub"
    
    print_status "Generating SSH key pair for environment: ${env}"
    
    # Check if key already exists
    if [[ -f "${private_key_file}" ]]; then
        print_warning "Private key already exists: ${private_key_file}"
        read -p "Do you want to overwrite it? (yes/no): " confirm
        if [[ "${confirm}" != "yes" ]]; then
            print_status "Skipping key generation for ${env}"
            return 0
        fi
    fi
    
    # Generate SSH key pair
    ssh-keygen -t rsa -b 4096 -f "${private_key_file}" -N "" -C "${PROJECT_NAME}-${env}"
    
    # Set proper permissions
    chmod 600 "${private_key_file}"
    chmod 644 "${public_key_file}"
    
    print_success "SSH key pair generated: ${private_key_file}"
}

# Function to import key pair to AWS
import_key_pair() {
    local env=$1
    local key_name="${env}-keypair"
    local public_key_file="${KEY_DIR}/${key_name}.pub"
    
    print_status "Importing key pair to AWS: ${key_name}"
    
    # Check if key pair already exists in AWS
    if aws ec2 describe-key-pairs --key-names "${key_name}" --region "${AWS_REGION}" &>/dev/null; then
        print_warning "Key pair already exists in AWS: ${key_name}"
        read -p "Do you want to delete and recreate it? (yes/no): " confirm
        if [[ "${confirm}" == "yes" ]]; then
            aws ec2 delete-key-pair --key-name "${key_name}" --region "${AWS_REGION}"
            print_status "Deleted existing key pair: ${key_name}"
        else
            print_status "Skipping key pair import for ${env}"
            return 0
        fi
    fi
    
    # Import key pair to AWS
    aws ec2 import-key-pair \
        --key-name "${key_name}" \
        --public-key-material fileb://"${public_key_file}" \
        --region "${AWS_REGION}" \
        --tag-specifications "ResourceType=key-pair,Tags=[{Key=Project,Value=${PROJECT_NAME}},{Key=Environment,Value=${env}},{Key=ManagedBy,Value=Terraform}]"
    
    print_success "Key pair imported to AWS: ${key_name}"
}

# Function to create key pair for environment
create_environment_keypair() {
    local env=$1
    
    print_status "Creating key pair for environment: ${env}"
    
    generate_ssh_key "${env}"
    import_key_pair "${env}"
    
    print_success "Key pair setup completed for environment: ${env}"
}

# Function to show summary
show_summary() {
    echo ""
    echo "=========================================="
    echo "  Key Pair Creation Summary"
    echo "=========================================="
    echo "Project Name: ${PROJECT_NAME}"
    echo "AWS Region: ${AWS_REGION}"
    echo "Key Directory: ${KEY_DIR}"
    echo "Environments: ${ENVIRONMENTS[*]}"
    echo ""
    
    print_status "Created key pairs:"
    for env in "${ENVIRONMENTS[@]}"; do
        local key_name="${env}-keypair"
        local private_key_file="${KEY_DIR}/${key_name}.pem"
        
        if [[ -f "${private_key_file}" ]]; then
            echo "  - ${env}: ${private_key_file}"
        fi
    done
    
    echo ""
    print_warning "IMPORTANT SECURITY NOTES:"
    echo "1. Keep your private keys secure and never share them"
    echo "2. Add ${KEY_DIR}/ to your .gitignore file"
    echo "3. Consider using AWS Systems Manager Session Manager instead of SSH"
    echo "4. Regularly rotate your key pairs"
    echo ""
    
    print_status "To connect to an instance:"
    echo "ssh -i ${KEY_DIR}/<env>-keypair.pem ec2-user@<instance-ip>"
}

# Main function
main() {
    echo "=========================================="
    echo "  AWS Key Pair Creation Script"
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
            --key-dir)
                KEY_DIR="$2"
                shift 2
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
    
    print_status "Project Name: ${PROJECT_NAME}"
    print_status "AWS Region: ${AWS_REGION}"
    print_status "Environments: ${ENVIRONMENTS[*]}"
    print_status "Key Directory: ${KEY_DIR}"
    echo ""
    
    # Check prerequisites
    check_prerequisites
    
    # Create key directory
    create_key_directory
    
    # Create key pairs for each environment
    for env in "${ENVIRONMENTS[@]}"; do
        create_environment_keypair "${env}"
        echo ""
    done
    
    # Show summary
    show_summary
    
    print_success "Key pair creation script completed successfully!"
}

# Run main function
main "$@"

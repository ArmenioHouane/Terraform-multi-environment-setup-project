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
PROJECT_NAME="multi-env-app"
AWS_REGION="us-east-1"
DRY_RUN=false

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
    echo "  environment            Environment (dev, staging, prod)"
    echo ""
    echo "Options:"
    echo "  --project-name NAME    Project name (default: multi-env-app)"
    echo "  --region REGION        AWS region (default: us-east-1)"
    echo "  --dry-run              Show what would be rotated without making changes"
    echo "  --help                 Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 dev                 Rotate secrets for dev environment"
    echo "  $0 prod --dry-run      Show what would be rotated in prod"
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
    
    # Check if jq is installed
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install it first."
        exit 1
    fi
    
    # Check if openssl is installed
    if ! command -v openssl &> /dev/null; then
        print_error "openssl is not installed. Please install it first."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Function to generate random password
generate_password() {
    local length=${1:-32}
    openssl rand -base64 ${length} | tr -d "=+/" | cut -c1-${length}
}

# Function to generate random API key
generate_api_key() {
    openssl rand -hex 32
}

# Function to generate JWT secret
generate_jwt_secret() {
    openssl rand -base64 64 | tr -d "=+/" | cut -c1-64
}

# Function to get current secret
get_current_secret() {
    local secret_name=$1
    
    aws secretsmanager get-secret-value \
        --secret-id "${secret_name}" \
        --region "${AWS_REGION}" \
        --query 'SecretString' \
        --output text 2>/dev/null || echo "{}"
}

# Function to update secret
update_secret() {
    local secret_name=$1
    local new_secret_value=$2
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        print_status "[DRY RUN] Would update secret: ${secret_name}"
        return 0
    fi
    
    aws secretsmanager update-secret \
        --secret-id "${secret_name}" \
        --secret-string "${new_secret_value}" \
        --region "${AWS_REGION}" \
        --description "Rotated on $(date -u +"%Y-%m-%d %H:%M:%S UTC")" \
        > /dev/null
    
    print_success "Updated secret: ${secret_name}"
}

# Function to rotate database password
rotate_database_password() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    
    print_status "Rotating database password..."
    
    # Get current secret
    local current_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${current_secret}" == "{}" ]]; then
        print_warning "Secret not found: ${secret_name}"
        return 1
    fi
    
    # Generate new password
    local new_password=$(generate_password 24)
    
    # Update secret with new password
    local updated_secret=$(echo "${current_secret}" | jq --arg pwd "${new_password}" '.database_password = $pwd')
    
    update_secret "${secret_name}" "${updated_secret}"
}

# Function to rotate API key
rotate_api_key() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    
    print_status "Rotating API key..."
    
    # Get current secret
    local current_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${current_secret}" == "{}" ]]; then
        print_warning "Secret not found: ${secret_name}"
        return 1
    fi
    
    # Generate new API key
    local new_api_key=$(generate_api_key)
    
    # Update secret with new API key
    local updated_secret=$(echo "${current_secret}" | jq --arg key "${new_api_key}" '.api_key = $key')
    
    update_secret "${secret_name}" "${updated_secret}"
}

# Function to rotate JWT secret
rotate_jwt_secret() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    
    print_status "Rotating JWT secret..."
    
    # Get current secret
    local current_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${current_secret}" == "{}" ]]; then
        print_warning "Secret not found: ${secret_name}"
        return 1
    fi
    
    # Generate new JWT secret
    local new_jwt_secret=$(generate_jwt_secret)
    
    # Update secret with new JWT secret
    local updated_secret=$(echo "${current_secret}" | jq --arg jwt "${new_jwt_secret}" '.jwt_secret = $jwt')
    
    update_secret "${secret_name}" "${updated_secret}"
}

# Function to rotate all secrets
rotate_all_secrets() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    
    print_status "Rotating all secrets for environment: ${ENVIRONMENT}"
    
    # Get current secret
    local current_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${current_secret}" == "{}" ]]; then
        print_error "Secret not found: ${secret_name}"
        print_error "Please ensure the secret exists before rotating"
        return 1
    fi
    
    # Generate new values
    local new_password=$(generate_password 24)
    local new_api_key=$(generate_api_key)
    local new_jwt_secret=$(generate_jwt_secret)
    
    # Create updated secret
    local updated_secret=$(echo "${current_secret}" | \
        jq --arg pwd "${new_password}" \
           --arg key "${new_api_key}" \
           --arg jwt "${new_jwt_secret}" \
           '.database_password = $pwd | .api_key = $key | .jwt_secret = $jwt')
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        print_status "[DRY RUN] Would rotate all secrets in: ${secret_name}"
        print_status "[DRY RUN] New secret structure:"
        echo "${updated_secret}" | jq '.'
        return 0
    fi
    
    update_secret "${secret_name}" "${updated_secret}"
    print_success "All secrets rotated successfully"
}

# Function to verify secret rotation
verify_rotation() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    
    print_status "Verifying secret rotation..."
    
    # Get updated secret
    local updated_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${updated_secret}" == "{}" ]]; then
        print_error "Failed to retrieve updated secret"
        return 1
    fi
    
    # Check if all required fields exist
    local required_fields=("database_password" "api_key" "jwt_secret")
    local missing_fields=()
    
    for field in "${required_fields[@]}"; do
        if ! echo "${updated_secret}" | jq -e ".${field}" > /dev/null 2>&1; then
            missing_fields+=("${field}")
        fi
    done
    
    if [[ ${#missing_fields[@]} -gt 0 ]]; then
        print_error "Missing required fields: ${missing_fields[*]}"
        return 1
    fi
    
    print_success "Secret rotation verification completed"
}

# Function to create backup of current secrets
backup_secrets() {
    local secret_name="${PROJECT_NAME}/${ENVIRONMENT}/app-secrets"
    local backup_dir="./backups"
    local backup_file="${backup_dir}/secrets-backup-${ENVIRONMENT}-$(date +%Y%m%d-%H%M%S).json"
    
    if [[ "${DRY_RUN}" == "true" ]]; then
        print_status "[DRY RUN] Would create backup: ${backup_file}"
        return 0
    fi
    
    print_status "Creating backup of current secrets..."
    
    # Create backup directory
    mkdir -p "${backup_dir}"
    
    # Get current secret and save to backup
    local current_secret=$(get_current_secret "${secret_name}")
    
    if [[ "${current_secret}" != "{}" ]]; then
        echo "${current_secret}" | jq '.' > "${backup_file}"
        chmod 600 "${backup_file}"
        print_success "Backup created: ${backup_file}"
    else
        print_warning "No current secret found to backup"
    fi
}

# Function to show rotation summary
show_summary() {
    echo ""
    echo "=========================================="
    echo "  Secret Rotation Summary"
    echo "=========================================="
    echo "Environment: ${ENVIRONMENT}"
    echo "Project: ${PROJECT_NAME}"
    echo "Region: ${AWS_REGION}"
    echo "Dry Run: ${DRY_RUN}"
    echo ""
    
    if [[ "${DRY_RUN}" == "false" ]]; then
        print_success "Secret rotation completed successfully!"
        echo ""
        print_warning "IMPORTANT NEXT STEPS:"
        echo "1. Update your application configuration to use the new secrets"
        echo "2. Restart your application instances to pick up the new secrets"
        echo "3. Test your application to ensure it's working with the new secrets"
        echo "4. Monitor your application logs for any authentication errors"
        echo ""
        print_status "To restart application instances:"
        echo "aws autoscaling start-instance-refresh --auto-scaling-group-name <asg-name>"
    else
        print_status "Dry run completed. Use without --dry-run to perform actual rotation."
    fi
}

# Main function
main() {
    echo "=========================================="
    echo "  AWS Secrets Rotation Script"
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
            --project-name)
                PROJECT_NAME="$2"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --dry-run)
                DRY_RUN=true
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
    print_status "Project Name: ${PROJECT_NAME}"
    print_status "AWS Region: ${AWS_REGION}"
    print_status "Dry Run: ${DRY_RUN}"
    echo ""
    
    # Check prerequisites
    check_prerequisites
    
    # Create backup of current secrets
    backup_secrets
    
    # Rotate all secrets
    rotate_all_secrets
    
    # Verify rotation (skip for dry run)
    if [[ "${DRY_RUN}" == "false" ]]; then
        verify_rotation
    fi
    
    # Show summary
    show_summary
    
    print_success "Secret rotation script completed!"
}

# Run main function
main "$@"

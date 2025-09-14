#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0
WARNING_CHECKS=0

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((PASSED_CHECKS++))
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
    ((WARNING_CHECKS++))
}

print_error() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((FAILED_CHECKS++))
}

# Function to increment total checks
check_start() {
    ((TOTAL_CHECKS++))
}

# Function to check for hardcoded secrets
check_hardcoded_secrets() {
    print_status "Checking for hardcoded secrets..."
    check_start
    
    local secret_patterns=(
        "password\s*=\s*['\"][^'\"]*['\"]"
        "secret\s*=\s*['\"][^'\"]*['\"]"
        "key\s*=\s*['\"][^'\"]*['\"]"
        "token\s*=\s*['\"][^'\"]*['\"]"
        "api_key\s*=\s*['\"][^'\"]*['\"]"
        "access_key\s*=\s*['\"][^'\"]*['\"]"
        "AKIA[0-9A-Z]{16}"
        "[0-9a-zA-Z/+]{40}"
    )
    
    local found_secrets=false
    
    for pattern in "${secret_patterns[@]}"; do
        if grep -r -i -E "${pattern}" . --exclude-dir=.git --exclude-dir=.terraform --exclude="*.sh" --exclude="validate-security.sh" 2>/dev/null; then
            found_secrets=true
        fi
    done
    
    if [[ "${found_secrets}" == "true" ]]; then
        print_error "Potential hardcoded secrets found in code"
    else
        print_success "No hardcoded secrets detected"
    fi
}

# Function to check Terraform configuration
check_terraform_config() {
    print_status "Validating Terraform configuration..."
    
    # Check if main.tf exists
    check_start
    if [[ -f "main.tf" ]]; then
        print_success "Main Terraform configuration file exists"
    else
        print_error "Main Terraform configuration file (main.tf) not found"
    fi
    
    # Check for provider version constraints
    check_start
    if grep -q "required_providers" main.tf 2>/dev/null; then
        print_success "Provider version constraints defined"
    else
        print_warning "Provider version constraints not found"
    fi
    
    # Check for backend configuration
    check_start
    if find environments -name "backend.tf" | grep -q .; then
        print_success "Backend configuration files found"
    else
        print_error "Backend configuration files not found"
    fi
}

# Function to check security group configurations
check_security_groups() {
    print_status "Checking security group configurations..."
    
    # Check for overly permissive rules
    check_start
    if grep -r "0.0.0.0/0" modules/security/ 2>/dev/null | grep -v "# Allow" | grep -v "HTTP\|HTTPS"; then
        print_warning "Found potentially overly permissive security group rules"
    else
        print_success "Security group rules appear properly restricted"
    fi
    
    # Check for SSH access restrictions
    check_start
    if grep -r "from_port.*=.*22" modules/ 2>/dev/null | grep -q "cidr_blocks.*=.*\[.*vpc"; then
        print_success "SSH access properly restricted to VPC"
    else
        print_warning "SSH access restrictions not found or may be too permissive"
    fi
}

# Function to check encryption configurations
check_encryption() {
    print_status "Checking encryption configurations..."
    
    # Check for KMS key usage
    check_start
    if grep -r "kms_key" modules/ 2>/dev/null | grep -q "aws_kms_key"; then
        print_success "KMS encryption configured"
    else
        print_error "KMS encryption not found"
    fi
    
    # Check for S3 bucket encryption
    check_start
    if grep -r "server_side_encryption_configuration" modules/ 2>/dev/null; then
        print_success "S3 bucket encryption configured"
    else
        print_warning "S3 bucket encryption configuration not found"
    fi
    
    # Check for EBS encryption
    check_start
    if grep -r "encrypted.*=.*true" modules/ 2>/dev/null; then
        print_success "EBS volume encryption enabled"
    else
        print_warning "EBS volume encryption not explicitly enabled"
    fi
}

# Function to check logging and monitoring
check_logging_monitoring() {
    print_status "Checking logging and monitoring configurations..."
    
    # Check for CloudTrail
    check_start
    if grep -r "aws_cloudtrail" modules/ 2>/dev/null; then
        print_success "CloudTrail logging configured"
    else
        print_error "CloudTrail logging not found"
    fi
    
    # Check for GuardDuty
    check_start
    if grep -r "aws_guardduty" modules/ 2>/dev/null; then
        print_success "GuardDuty threat detection configured"
    else
        print_warning "GuardDuty threat detection not found"
    fi
    
    # Check for Config
    check_start
    if grep -r "aws_config" modules/ 2>/dev/null; then
        print_success "AWS Config compliance monitoring configured"
    else
        print_warning "AWS Config compliance monitoring not found"
    fi
    
    # Check for CloudWatch logging
    check_start
    if grep -r "aws_cloudwatch_log_group" modules/ 2>/dev/null; then
        print_success "CloudWatch logging configured"
    else
        print_warning "CloudWatch logging not found"
    fi
}

# Function to check WAF configuration
check_waf() {
    print_status "Checking WAF configuration..."
    
    # Check for WAF Web ACL
    check_start
    if grep -r "aws_wafv2_web_acl" modules/ 2>/dev/null; then
        print_success "WAF Web ACL configured"
    else
        print_error "WAF Web ACL not found"
    fi
    
    # Check for rate limiting
    check_start
    if grep -r "rate_based_statement" modules/ 2>/dev/null; then
        print_success "WAF rate limiting configured"
    else
        print_warning "WAF rate limiting not found"
    fi
    
    # Check for managed rules
    check_start
    if grep -r "managed_rule_group_statement" modules/ 2>/dev/null; then
        print_success "WAF managed rules configured"
    else
        print_warning "WAF managed rules not found"
    fi
}

# Function to check IAM configurations
check_iam() {
    print_status "Checking IAM configurations..."
    
    # Check for least privilege policies
    check_start
    if grep -r "aws_iam_role_policy" modules/ 2>/dev/null | grep -q "Resource.*=.*\*"; then
        print_warning "Found IAM policies with wildcard resources - review for least privilege"
    else
        print_success "IAM policies appear to follow least privilege principle"
    fi
    
    # Check for service-linked roles
    check_start
    if grep -r "assume_role_policy" modules/ 2>/dev/null; then
        print_success "Service-linked IAM roles configured"
    else
        print_warning "Service-linked IAM roles not found"
    fi
}

# Function to check secrets management
check_secrets_management() {
    print_status "Checking secrets management..."
    
    # Check for Secrets Manager
    check_start
    if grep -r "aws_secretsmanager" modules/ 2>/dev/null; then
        print_success "AWS Secrets Manager configured"
    else
        print_warning "AWS Secrets Manager not found"
    fi
    
    # Check for parameter store usage
    check_start
    if grep -r "ssm:GetParameter" modules/ 2>/dev/null; then
        print_success "SSM Parameter Store access configured"
    else
        print_warning "SSM Parameter Store access not found"
    fi
}

# Function to check network security
check_network_security() {
    print_status "Checking network security configurations..."
    
    # Check for private subnets
    check_start
    if grep -r "private.*subnet" modules/ 2>/dev/null; then
        print_success "Private subnets configured"
    else
        print_error "Private subnets not found"
    fi
    
    # Check for NAT Gateway
    check_start
    if grep -r "aws_nat_gateway" modules/ 2>/dev/null; then
        print_success "NAT Gateway configured for private subnet internet access"
    else
        print_warning "NAT Gateway not found"
    fi
    
    # Check for Network ACLs
    check_start
    if grep -r "aws_network_acl" modules/ 2>/dev/null; then
        print_success "Network ACLs configured"
    else
        print_warning "Network ACLs not found"
    fi
    
    # Check for VPC Flow Logs
    check_start
    if grep -r "aws_flow_log" modules/ 2>/dev/null; then
        print_success "VPC Flow Logs configured"
    else
        print_warning "VPC Flow Logs not found"
    fi
}

# Function to check backup and disaster recovery
check_backup_dr() {
    print_status "Checking backup and disaster recovery..."
    
    # Check for S3 versioning
    check_start
    if grep -r "versioning_configuration" modules/ 2>/dev/null; then
        print_success "S3 bucket versioning enabled"
    else
        print_warning "S3 bucket versioning not found"
    fi
    
    # Check for multi-region setup
    check_start
    if grep -r "is_multi_region_trail.*=.*true" modules/ 2>/dev/null; then
        print_success "Multi-region CloudTrail configured"
    else
        print_warning "Multi-region CloudTrail not found"
    fi
}

# Function to check compliance configurations
check_compliance() {
    print_status "Checking compliance configurations..."
    
    # Check for Config rules
    check_start
    if grep -r "aws_config_config_rule" modules/ 2>/dev/null; then
        print_success "AWS Config compliance rules configured"
    else
        print_warning "AWS Config compliance rules not found"
    fi
    
    # Check for resource tagging
    check_start
    if grep -r "tags.*=" modules/ 2>/dev/null | grep -q "Environment\|Project"; then
        print_success "Resource tagging strategy implemented"
    else
        print_warning "Consistent resource tagging not found"
    fi
}

# Function to show summary
show_summary() {
    echo ""
    echo "=========================================="
    echo "  Security Validation Summary"
    echo "=========================================="
    echo "Total Checks: ${TOTAL_CHECKS}"
    echo -e "${GREEN}Passed: ${PASSED_CHECKS}${NC}"
    echo -e "${YELLOW}Warnings: ${WARNING_CHECKS}${NC}"
    echo -e "${RED}Failed: ${FAILED_CHECKS}${NC}"
    echo ""
    
    local score=$((PASSED_CHECKS * 100 / TOTAL_CHECKS))
    
    if [[ ${score} -ge 90 ]]; then
        print_success "Security Score: ${score}% - Excellent"
    elif [[ ${score} -ge 80 ]]; then
        print_warning "Security Score: ${score}% - Good"
    elif [[ ${score} -ge 70 ]]; then
        print_warning "Security Score: ${score}% - Needs Improvement"
    else
        print_error "Security Score: ${score}% - Critical Issues Found"
    fi
    
    echo ""
    if [[ ${FAILED_CHECKS} -gt 0 ]]; then
        print_error "Critical security issues found. Please address failed checks before deployment."
        return 1
    elif [[ ${WARNING_CHECKS} -gt 0 ]]; then
        print_warning "Security warnings found. Consider addressing these issues."
        return 0
    else
        print_success "All security checks passed!"
        return 0
    fi
}

# Main function
main() {
    echo "=========================================="
    echo "  Terraform Security Validation"
    echo "=========================================="
    echo ""
    
    # Run all security checks
    check_hardcoded_secrets
    echo ""
    
    check_terraform_config
    echo ""
    
    check_security_groups
    echo ""
    
    check_encryption
    echo ""
    
    check_logging_monitoring
    echo ""
    
    check_waf
    echo ""
    
    check_iam
    echo ""
    
    check_secrets_management
    echo ""
    
    check_network_security
    echo ""
    
    check_backup_dr
    echo ""
    
    check_compliance
    echo ""
    
    # Show summary and exit with appropriate code
    show_summary
}

# Run main function
main "$@"

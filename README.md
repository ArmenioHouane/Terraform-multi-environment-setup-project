# Terraform Multi-Environment Infrastructure

A comprehensive, production-ready Terraform infrastructure setup for deploying scalable web applications across multiple environments (dev, staging, prod) on AWS.

## 🏗️ Architecture Overview

This infrastructure implements a secure, scalable, and highly available architecture with:

- **Multi-AZ VPC** with public and private subnets
- **Auto Scaling Group** with Application Load Balancer
- **Comprehensive security** with WAF, GuardDuty, CloudTrail
- **Monitoring and logging** with CloudWatch and Config
- **Secrets management** with AWS Secrets Manager
- **Infrastructure as Code** with modular Terraform design

## 🚀 Quick Start

### Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) >= 1.0
- [AWS CLI](https://aws.amazon.com/cli/) configured with appropriate permissions
- [jq](https://stedolan.github.io/jq/) for JSON processing
- [OpenSSL](https://www.openssl.org/) for key generation

### 1. Clone and Setup

\`\`\`bash
git clone <repository-url>
cd terraform-multi-env

# Copy example configuration
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
\`\`\`

### 2. Initialize Backend

\`\`\`bash
# Setup S3 buckets and DynamoDB tables for all environments
make setup-backend

# Or for a specific environment
./scripts/setup-backend.sh --environment dev
\`\`\`

### 3. Create Key Pairs

\`\`\`bash
# Create EC2 key pairs for all environments
make create-keypairs

# Keys will be stored in ./keys/ directory
\`\`\`

### 4. Deploy Infrastructure

\`\`\`bash
# Deploy to development environment
make deploy ENVIRONMENT=dev

# Deploy to staging
make deploy ENVIRONMENT=staging

# Deploy to production (with confirmation)
make prod-deploy
\`\`\`

## 📁 Project Structure

\`\`\`
├── main.tf                     # Main Terraform configuration
├── variables.tf                # Input variables
├── outputs.tf                  # Output values
├── terraform.tfvars.example    # Example variables file
├── Makefile                    # Automation commands
├── .gitignore                  # Git ignore rules
│
├── modules/                    # Terraform modules
│   ├── vpc/                   # VPC and networking
│   ├── application/           # EC2, ALB, Auto Scaling
│   └── security/              # WAF, KMS, CloudTrail, etc.
│
├── environments/              # Environment-specific configs
│   ├── dev/
│   ├── staging/
│   └── prod/
│
├── scripts/                   # Automation scripts
│   ├── setup-backend.sh      # Backend initialization
│   ├── deploy.sh             # Deployment automation
│   ├── create-keypairs.sh    # SSH key management
│   ├── validate-security.sh  # Security validation
│   └── rotate-secrets.sh     # Secret rotation
│
└── docs/                     # Documentation
    ├── ARCHITECTURE.md       # Detailed architecture
    └── SECURITY.md          # Security implementation
\`\`\`

## 🛠️ Available Commands

### Setup Commands
\`\`\`bash
make setup                    # Complete setup (backend + keypairs)
make setup-backend           # Setup Terraform backend
make create-keypairs         # Create EC2 key pairs
\`\`\`

### Deployment Commands
\`\`\`bash
make deploy ENVIRONMENT=dev  # Deploy to specific environment
make plan ENVIRONMENT=dev    # Plan deployment
make destroy ENVIRONMENT=dev # Destroy environment
make deploy-all              # Deploy to all environments
\`\`\`

### Security Commands
\`\`\`bash
make security-scan           # Run security validation
make rotate-secrets ENVIRONMENT=dev  # Rotate secrets
make rotate-secrets-dry-run ENVIRONMENT=dev  # Dry run rotation
\`\`\`

### Maintenance Commands
\`\`\`bash
make clean                   # Clean temporary files
make format                  # Format Terraform files
make show-outputs ENVIRONMENT=dev  # Show outputs
make logs ENVIRONMENT=dev    # Show application logs
\`\`\`

## 🌍 Environment Configuration

### Development Environment
- **Instance Type**: t3.micro
- **Capacity**: 1-2 instances
- **WAF Rate Limit**: 1000 req/5min
- **Log Retention**: 7 days

### Staging Environment
- **Instance Type**: t3.small
- **Capacity**: 1-3 instances
- **WAF Rate Limit**: 1500 req/5min
- **Log Retention**: 14 days

### Production Environment
- **Instance Type**: t3.medium
- **Capacity**: 2-6 instances
- **WAF Rate Limit**: 2000 req/5min
- **Log Retention**: 90 days

## 🔒 Security Features

### Network Security
- Private subnets for application instances
- NAT Gateways for secure internet access
- Security Groups with least privilege access
- Network ACLs for additional protection
- VPC Flow Logs for network monitoring

### Application Security
- AWS WAF with rate limiting and managed rules
- SSL/TLS encryption in transit
- KMS encryption for data at rest
- Secrets Manager for sensitive data
- IAM roles with minimal permissions

### Monitoring & Compliance
- CloudTrail for API logging
- GuardDuty for threat detection
- AWS Config for compliance monitoring
- CloudWatch for metrics and alerting
- Centralized logging and monitoring

## 📊 Monitoring and Alerting

### CloudWatch Metrics
- CPU utilization monitoring
- Memory and disk usage tracking
- Network performance metrics
- Application-specific metrics

### Auto Scaling
- CPU-based scaling policies
- CloudWatch alarms for scaling triggers
- Health checks and automatic replacement
- Rolling deployments for updates

### Logging
- Application logs via CloudWatch Agent
- Load balancer access logs
- VPC Flow Logs for network analysis
- CloudTrail for audit logging

## 🔄 Deployment Workflow

### Development Workflow
1. Make changes to Terraform code
2. Run security validation: `make security-scan`
3. Plan deployment: `make plan ENVIRONMENT=dev`
4. Deploy to dev: `make deploy ENVIRONMENT=dev`
5. Test and validate changes

### Production Workflow
1. Deploy to staging: `make deploy ENVIRONMENT=staging`
2. Run integration tests
3. Plan production: `make prod-plan`
4. Deploy to production: `make prod-deploy`
5. Monitor and validate

## 🔐 Secrets Management

### Initial Setup
Secrets are automatically created during deployment with default values. Update them immediately:

\`\`\`bash
# Rotate all secrets for an environment
make rotate-secrets ENVIRONMENT=prod

# Dry run to see what would be rotated
make rotate-secrets-dry-run ENVIRONMENT=prod
\`\`\`

### Secret Types
- **Database passwords**: Auto-generated 24-character passwords
- **API keys**: 64-character hexadecimal keys
- **JWT secrets**: 64-character base64 secrets

### Rotation Schedule
- **Development**: Manual rotation
- **Staging**: Quarterly rotation
- **Production**: Monthly rotation

## 🚨 Disaster Recovery

### Backup Strategy
- Terraform state stored in versioned S3 buckets
- Infrastructure code in version control
- Automated state backups: `make backup ENVIRONMENT=prod`
- Cross-region CloudTrail logging

### Recovery Procedures
1. **State Recovery**: Restore from S3 version history
2. **Infrastructure Recovery**: Re-deploy from code
3. **Data Recovery**: Restore from backups (if applicable)
4. **Validation**: Run security and functionality tests

## 📈 Cost Optimization

### Environment Sizing
- **Dev**: Minimal resources for development
- **Staging**: Production-like for testing
- **Production**: Optimized for performance and availability

### Cost Controls
- Auto Scaling to match demand
- Scheduled shutdown for dev/staging (optional)
- Reserved Instances for production workloads
- Regular cost reviews and optimization

## 🤝 Contributing

### Development Setup
1. Fork the repository
2. Create a feature branch
3. Make changes and test thoroughly
4. Run security validation
5. Submit a pull request

### Code Standards
- Follow Terraform best practices
- Use consistent naming conventions
- Document all variables and outputs
- Include security considerations
- Test in development environment first

## 📚 Additional Documentation

- [Architecture Details](docs/ARCHITECTURE.md) - Comprehensive architecture documentation
- [Security Guide](docs/SECURITY.md) - Security implementation and best practices
- [Troubleshooting](docs/troubleshooting/common-issues.md) - Common issues and solutions

## 🆘 Support

### Getting Help
1. Check the troubleshooting guide
2. Review CloudWatch logs and metrics
3. Validate security configurations
4. Open an issue with detailed information

### Emergency Procedures
- **Security Incident**: Run `make security-scan` and review findings
- **Service Outage**: Check Auto Scaling Group and Load Balancer health
- **Data Breach**: Rotate secrets immediately and review access logs

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🏷️ Tags

`terraform` `aws` `infrastructure` `devops` `multi-environment` `security` `automation` `iac` `cloud` `scalable`

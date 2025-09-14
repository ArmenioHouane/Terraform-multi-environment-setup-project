# Terraform Multi-Environment Infrastructure Makefile

# Default values
PROJECT_NAME ?= multi-env-app
AWS_REGION ?= us-east-1
ENVIRONMENT ?= dev

# Colors
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
NC := \033[0m # No Color

# Help target
.PHONY: help
help: ## Show this help message
	@echo "$(BLUE)Terraform Multi-Environment Infrastructure$(NC)"
	@echo "=========================================="
	@echo ""
	@echo "$(GREEN)Available targets:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)Environment variables:$(NC)"
	@echo "  PROJECT_NAME    Project name (default: $(PROJECT_NAME))"
	@echo "  AWS_REGION      AWS region (default: $(AWS_REGION))"
	@echo "  ENVIRONMENT     Environment (default: $(ENVIRONMENT))"
	@echo ""
	@echo "$(GREEN)Examples:$(NC)"
	@echo "  make setup                    # Setup backend for all environments"
	@echo "  make deploy ENVIRONMENT=dev   # Deploy to dev environment"
	@echo "  make plan ENVIRONMENT=prod    # Plan deployment to prod"
	@echo "  make destroy ENVIRONMENT=dev  # Destroy dev environment"

# Setup targets
.PHONY: setup
setup: setup-backend create-keypairs ## Setup backend and create keypairs for all environments
	@echo "$(GREEN)Setup completed successfully!$(NC)"

.PHONY: setup-backend
setup-backend: ## Create S3 buckets and DynamoDB tables for Terraform state
	@echo "$(BLUE)Setting up Terraform backend...$(NC)"
	@./scripts/setup-backend.sh --project-name $(PROJECT_NAME) --region $(AWS_REGION)

.PHONY: create-keypairs
create-keypairs: ## Create EC2 key pairs for all environments
	@echo "$(BLUE)Creating EC2 key pairs...$(NC)"
	@./scripts/create-keypairs.sh --project-name $(PROJECT_NAME) --region $(AWS_REGION)

# Deployment targets
.PHONY: init
init: ## Initialize Terraform for specific environment
	@echo "$(BLUE)Initializing Terraform for $(ENVIRONMENT)...$(NC)"
	@cd environments/$(ENVIRONMENT) && \
		cp ../../main.tf . && \
		cp ../../variables.tf . && \
		cp ../../outputs.tf . && \
		terraform init -upgrade

.PHONY: validate
validate: init ## Validate Terraform configuration
	@echo "$(BLUE)Validating Terraform configuration for $(ENVIRONMENT)...$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform validate

.PHONY: plan
plan: validate ## Plan Terraform deployment
	@echo "$(BLUE)Planning Terraform deployment for $(ENVIRONMENT)...$(NC)"
	@cd environments/$(ENVIRONMENT) && \
		terraform plan -var-file="terraform.tfvars" -out="tfplan"

.PHONY: apply
apply: plan ## Apply Terraform configuration
	@echo "$(BLUE)Applying Terraform configuration for $(ENVIRONMENT)...$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform apply "tfplan"
	@$(MAKE) show-outputs

.PHONY: deploy
deploy: ## Deploy infrastructure using deployment script
	@echo "$(BLUE)Deploying infrastructure for $(ENVIRONMENT)...$(NC)"
	@./scripts/deploy.sh $(ENVIRONMENT)

.PHONY: deploy-auto
deploy-auto: ## Deploy infrastructure with auto-approval
	@echo "$(BLUE)Deploying infrastructure for $(ENVIRONMENT) with auto-approval...$(NC)"
	@./scripts/deploy.sh $(ENVIRONMENT) --auto-approve

.PHONY: destroy
destroy: ## Destroy infrastructure
	@echo "$(RED)Destroying infrastructure for $(ENVIRONMENT)...$(NC)"
	@read -p "Are you sure you want to destroy $(ENVIRONMENT) environment? (yes/no): " confirm && \
		if [ "$$confirm" = "yes" ]; then \
			./scripts/deploy.sh $(ENVIRONMENT) --destroy; \
		else \
			echo "$(YELLOW)Destruction cancelled$(NC)"; \
		fi

.PHONY: destroy-auto
destroy-auto: ## Destroy infrastructure with auto-approval
	@echo "$(RED)Destroying infrastructure for $(ENVIRONMENT) with auto-approval...$(NC)"
	@./scripts/deploy.sh $(ENVIRONMENT) --destroy --auto-approve

# Information targets
.PHONY: show-outputs
show-outputs: ## Show Terraform outputs
	@echo "$(BLUE)Terraform outputs for $(ENVIRONMENT):$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform output

.PHONY: show-state
show-state: ## Show Terraform state
	@echo "$(BLUE)Terraform state for $(ENVIRONMENT):$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform state list

.PHONY: show-resources
show-resources: ## Show deployed resources
	@echo "$(BLUE)Deployed resources for $(ENVIRONMENT):$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform state list | sort

# Security targets
.PHONY: security-scan
security-scan: ## Run security validation
	@echo "$(BLUE)Running security validation...$(NC)"
	@./scripts/validate-security.sh

.PHONY: rotate-secrets
rotate-secrets: ## Rotate secrets for environment
	@echo "$(BLUE)Rotating secrets for $(ENVIRONMENT)...$(NC)"
	@./scripts/rotate-secrets.sh $(ENVIRONMENT) --project-name $(PROJECT_NAME) --region $(AWS_REGION)

.PHONY: rotate-secrets-dry-run
rotate-secrets-dry-run: ## Dry run secret rotation
	@echo "$(BLUE)Dry run secret rotation for $(ENVIRONMENT)...$(NC)"
	@./scripts/rotate-secrets.sh $(ENVIRONMENT) --project-name $(PROJECT_NAME) --region $(AWS_REGION) --dry-run

# Maintenance targets
.PHONY: clean
clean: ## Clean temporary files
	@echo "$(BLUE)Cleaning temporary files...$(NC)"
	@find . -name "*.tfplan" -delete
	@find . -name ".terraform.lock.hcl" -delete
	@find environments -name "main.tf" -delete
	@find environments -name "variables.tf" -delete
	@find environments -name "outputs.tf" -delete
	@echo "$(GREEN)Cleanup completed$(NC)"

.PHONY: format
format: ## Format Terraform files
	@echo "$(BLUE)Formatting Terraform files...$(NC)"
	@terraform fmt -recursive .

.PHONY: docs
docs: ## Generate documentation
	@echo "$(BLUE)Generating documentation...$(NC)"
	@./scripts/generate-docs.sh

# Development targets
.PHONY: dev-setup
dev-setup: ## Setup development environment
	@$(MAKE) setup-backend ENVIRONMENT=dev
	@$(MAKE) create-keypairs ENVIRONMENT=dev
	@$(MAKE) deploy ENVIRONMENT=dev

.PHONY: dev-deploy
dev-deploy: ## Deploy to development environment
	@$(MAKE) deploy ENVIRONMENT=dev

.PHONY: dev-destroy
dev-destroy: ## Destroy development environment
	@$(MAKE) destroy ENVIRONMENT=dev

# Staging targets
.PHONY: staging-deploy
staging-deploy: ## Deploy to staging environment
	@$(MAKE) deploy ENVIRONMENT=staging

.PHONY: staging-destroy
staging-destroy: ## Destroy staging environment
	@$(MAKE) destroy ENVIRONMENT=staging

# Production targets
.PHONY: prod-plan
prod-plan: ## Plan production deployment
	@$(MAKE) plan ENVIRONMENT=prod

.PHONY: prod-deploy
prod-deploy: ## Deploy to production environment
	@echo "$(RED)Deploying to PRODUCTION environment$(NC)"
	@read -p "Are you sure you want to deploy to production? (yes/no): " confirm && \
		if [ "$$confirm" = "yes" ]; then \
			$(MAKE) deploy ENVIRONMENT=prod; \
		else \
			echo "$(YELLOW)Production deployment cancelled$(NC)"; \
		fi

.PHONY: prod-destroy
prod-destroy: ## Destroy production environment
	@echo "$(RED)WARNING: This will destroy the PRODUCTION environment!$(NC)"
	@read -p "Type 'DELETE PRODUCTION' to confirm: " confirm && \
		if [ "$$confirm" = "DELETE PRODUCTION" ]; then \
			$(MAKE) destroy ENVIRONMENT=prod; \
		else \
			echo "$(YELLOW)Production destruction cancelled$(NC)"; \
		fi

# Monitoring targets
.PHONY: logs
logs: ## Show application logs
	@echo "$(BLUE)Fetching logs for $(ENVIRONMENT)...$(NC)"
	@aws logs describe-log-groups --log-group-name-prefix "/aws/ec2/$(PROJECT_NAME)-$(ENVIRONMENT)" --region $(AWS_REGION) --query 'logGroups[].logGroupName' --output table

.PHONY: metrics
metrics: ## Show CloudWatch metrics
	@echo "$(BLUE)CloudWatch metrics for $(ENVIRONMENT):$(NC)"
	@aws cloudwatch list-metrics --namespace "AWS/ApplicationELB" --region $(AWS_REGION) --query 'Metrics[].MetricName' --output table

.PHONY: status
status: ## Show infrastructure status
	@echo "$(BLUE)Infrastructure status for $(ENVIRONMENT):$(NC)"
	@cd environments/$(ENVIRONMENT) && terraform show -json | jq -r '.values.root_module.resources[] | select(.type == "aws_lb") | .values.dns_name' 2>/dev/null || echo "No load balancer found"

# Utility targets
.PHONY: ssh-config
ssh-config: ## Generate SSH config for instances
	@echo "$(BLUE)SSH configuration for $(ENVIRONMENT):$(NC)"
	@echo "# Add this to your ~/.ssh/config"
	@echo "Host $(PROJECT_NAME)-$(ENVIRONMENT)"
	@echo "  HostName <instance-ip>"
	@echo "  User ec2-user"
	@echo "  IdentityFile ./keys/$(ENVIRONMENT)-keypair.pem"
	@echo "  StrictHostKeyChecking no"

.PHONY: backup
backup: ## Backup Terraform state
	@echo "$(BLUE)Backing up Terraform state for $(ENVIRONMENT)...$(NC)"
	@mkdir -p backups
	@aws s3 cp s3://$(PROJECT_NAME)-terraform-state-$(ENVIRONMENT)/$(ENVIRONMENT)/terraform.tfstate backups/terraform-state-$(ENVIRONMENT)-$(shell date +%Y%m%d-%H%M%S).tfstate --region $(AWS_REGION)
	@echo "$(GREEN)State backup completed$(NC)"

# Multi-environment targets
.PHONY: deploy-all
deploy-all: ## Deploy to all environments
	@echo "$(BLUE)Deploying to all environments...$(NC)"
	@$(MAKE) deploy ENVIRONMENT=dev
	@$(MAKE) deploy ENVIRONMENT=staging
	@$(MAKE) deploy ENVIRONMENT=prod

.PHONY: plan-all
plan-all: ## Plan deployment for all environments
	@echo "$(BLUE)Planning deployment for all environments...$(NC)"
	@$(MAKE) plan ENVIRONMENT=dev
	@$(MAKE) plan ENVIRONMENT=staging
	@$(MAKE) plan ENVIRONMENT=prod

.PHONY: security-scan-all
security-scan-all: ## Run security scan for all environments
	@echo "$(BLUE)Running security scan for all environments...$(NC)"
	@for env in dev staging prod; do \
		echo "$(YELLOW)Scanning $$env environment...$(NC)"; \
		$(MAKE) security-scan ENVIRONMENT=$$env; \
	done

# Default target
.DEFAULT_GOAL := help

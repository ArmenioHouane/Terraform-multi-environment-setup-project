terraform {
  backend "s3" {
    bucket         = "multi-env-app-terraform-state-staging"
    key            = "staging/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "multi-env-app-terraform-locks-staging"
  }
}

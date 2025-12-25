terraform {
  backend "s3" {
    bucket = "qamar-terraform-state-2772"
    key    = "customer-inquiry-site/terraform.tfstate"
    region = "us-east-1"
  }
}

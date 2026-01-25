terraform {
  backend "s3" {
    bucket = "portfolio-state-2026-bucket"
    key    = "state/terraform.tfstate"
    region = "us-east-2"
  }
}
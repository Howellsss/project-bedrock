# Remote state. Backend blocks cannot use variables, so the student ID is written out.
# The bucket is created by hand (Stage 2.1) and is the only resource outside Terraform.
terraform {
  backend "s3" {
    bucket       = "bedrock-tfstate-altsoebar0260261"
    key          = "project-bedrock/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

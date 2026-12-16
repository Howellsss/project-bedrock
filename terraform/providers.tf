terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  emulator_endpoint = "https://127.0.0.1:9297"
  emulator_dir      = pathexpand("~/.aws/emulator/9297")
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project = "barakat-2026-capstone"
    }
  }

  # Emulator switch: every line below is null (unset) unless use_emulator = true,
  # so with the default (false) the provider behaves exactly as normal.
  custom_ca_bundle            = var.use_emulator ? "${local.emulator_dir}/ca.pem" : null
  shared_credentials_files    = var.use_emulator ? ["${local.emulator_dir}/emulator_credentials"] : null
  skip_credentials_validation = var.use_emulator ? true : null
  skip_metadata_api_check     = var.use_emulator ? true : null
  skip_region_validation      = var.use_emulator ? true : null

  dynamic "endpoints" {
    for_each = var.use_emulator ? [1] : []

    content {
      ec2            = local.emulator_endpoint
      eks            = local.emulator_endpoint
      ecr            = local.emulator_endpoint
      elasticache    = local.emulator_endpoint
      iam            = local.emulator_endpoint
      secretsmanager = local.emulator_endpoint
      sts            = local.emulator_endpoint
    }
  }
}

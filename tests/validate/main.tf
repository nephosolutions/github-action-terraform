# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# Fixture of the validate action: one provider from the public registry and no lock file, so terraform init passes
# with lockfile update and fails with readonly.
terraform {
  required_version = ">= 1.7.0"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

variable "prefix" {
  description = "The pet name's prefix."
  type        = string
  default     = "ci"
}

resource "random_pet" "this" {
  prefix = var.prefix
}

output "name" {
  description = "The pet name."
  value       = random_pet.this.id
}

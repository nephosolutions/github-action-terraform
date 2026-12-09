# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# Fixture of the tflint action: a root calling a local module, both linted by one recursive run, each with its own
# configuration (README.md, "tflint").
terraform {
  required_version = ">= 1.7.0"
}

variable "name" {
  description = "Who to greet."
  type        = string
  default     = "world"
}

module "greeting" {
  source = "./modules/greeting"

  name = var.name
}

output "greeting" {
  description = "The greeting."
  value       = module.greeting.text
}

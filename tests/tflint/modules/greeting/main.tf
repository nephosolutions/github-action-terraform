# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
terraform {
  required_version = ">= 1.7.0"
}

variable "name" {
  description = "Who to greet."
  type        = string
}

output "text" {
  description = "The greeting."
  value       = "Hello, ${var.name}!"
}

# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
run "prefix" {
  command = apply

  variables {
    prefix = "test"
  }

  assert {
    condition     = startswith(output.name, "test-")
    error_message = "The pet name must start with the prefix."
  }
}

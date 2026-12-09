# SPDX-FileCopyrightText: 2026 NephoSolutions srl
# SPDX-License-Identifier: Apache-2.0
#
# Applies to this directory only: with --recursive, modules/greeting gets TFLint's defaults.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

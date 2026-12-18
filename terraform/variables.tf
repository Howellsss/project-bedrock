# Input variables for Project Bedrock.
variable "use_emulator" {
  type    = bool
  default = false
}

variable "region" {
  type    = string
  default = "us-east-1"
}

# owner/repo of the GitHub repository allowed to assume bedrock-github-actions
variable "github_repo" {
  type    = string
  default = "Howellsss/project-bedrock"
}

# Where the 80% budget alert is sent. No default on purpose: pass it with
# TF_VAR_budget_email (laptop) or the BUDGET_EMAIL repository variable (pipeline).
variable "budget_email" {
  type = string
}

variable "location" {
  description = "Azure for Students allows only a few regions; Sweden Central supports every service used here."
  type        = string
  default     = "swedencentral"
}

variable "resource_group_name" {
  type    = string
  default = "rg-crc"
}

variable "name_suffix" {
  description = "Suffix for globally unique names."
  type        = string
  default     = "furkan"
}

variable "github_oidc_subject" {
  description = "Subject claim GitHub sends for pushes to main (uses immutable owner/repo IDs)."
  type        = string
  default     = "repo:Frknzn@194225038/cloud-resume-azure@1474342653:ref:refs/heads/main"
}

variable "tags" {
  type = map(string)
  default = {
    project    = "cloud-resume-challenge"
    managed_by = "terraform"
  }
}

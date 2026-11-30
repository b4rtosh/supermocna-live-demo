variable "project_id" {
  description = "Google Cloud project ID (created manually in the console)."
  type        = string
}

variable "region" {
  description = "Bucket region. europe-central2 = Warsaw."
  type        = string
  default     = "europe-central2"
}

variable "viewer_member" {
  description = "Principal that gets read-only access to the files, e.g. \"group:marketing@example.com\" or \"user:anna@example.com\". Empty = skip."
  type        = string
  default     = ""
}

variable "retention_seconds" {
  description = "Retention policy in seconds. 0 = disabled. With retention > 0, terraform destroy cannot delete objects until the period has passed."
  type        = number
  default     = 0
}

variable "signer_member" {
  description = "Account allowed to create signed URLs, e.g. \"user:you@example.com\". Allowed to sign as the demo1-app service account (signed URLs). Empty = skip."
  type        = string
  default     = ""
}

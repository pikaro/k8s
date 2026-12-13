variable "admin_endpoint" {
  description = "Garage admin API URL, reached through `kubectl port-forward` while applying."
  type        = string
  default     = "http://localhost:3903"
}

variable "s3_region" {
  description = "S3 region Garage answers to. Must match `s3_region` in services/platform/garage/values.yaml."
  type        = string
  default     = "garage"
}

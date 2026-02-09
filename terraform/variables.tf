variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "ap-southeast-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "npi-datalake"
}

variable "environment" {
  description = "Environment (dev, staging, prod, sandbox)"
  type        = string
  default     = "sandbox"
}

variable "owner" {
  description = "Owner/team responsible for the resources"
  type        = string
  default     = "data-engineering"
}

#############################################
# Budget Variables
#############################################

variable "monthly_budget_limit" {
  description = "Monthly budget limit in USD for the entire project"
  type        = string
  default     = "50.00"
}

variable "s3_budget_limit" {
  description = "Monthly budget limit in USD for S3 costs"
  type        = string
  default     = "20.00"
}

variable "athena_budget_limit" {
  description = "Monthly budget limit in USD for Athena costs"
  type        = string
  default     = "10.00"
}

variable "budget_alert_emails" {
  description = "List of email addresses to receive budget alerts"
  type        = list(string)
  default     = ["your-email@example.com"]
}

#############################################
# Glue Variables
#############################################

variable "glue_crawler_schedule" {
  description = "Cron schedule for Glue crawlers (e.g., 'cron(0 2 * * ? *)' for daily at 2 AM UTC)"
  type        = string
  default     = "cron(0 2 * * ? *)" # Daily at 2 AM UTC
}

#############################################
# Athena Variables
#############################################

variable "athena_results_retention_days" {
  description = "Number of days to retain Athena query results"
  type        = number
  default     = 30
}

#############################################
# S3 Lifecycle Variables
#############################################

variable "bronze_glacier_transition_days" {
  description = "Days after which bronze data transitions to Glacier"
  type        = number
  default     = 90
}

variable "enable_s3_versioning" {
  description = "Enable S3 versioning for data protection"
  type        = bool
  default     = true
}

#############################################
# Tags
#############################################

variable "additional_tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}


output "bronze_bucket_name" {
  description = "Name of the bronze layer S3 bucket"
  value       = aws_s3_bucket.bronze.id
}

output "bronze_bucket_arn" {
  description = "ARN of the bronze layer S3 bucket"
  value       = aws_s3_bucket.bronze.arn
}

output "silver_bucket_name" {
  description = "Name of the silver layer S3 bucket"
  value       = aws_s3_bucket.silver.id
}

output "silver_bucket_arn" {
  description = "ARN of the silver layer S3 bucket"
  value       = aws_s3_bucket.silver.arn
}

output "gold_bucket_name" {
  description = "Name of the gold layer S3 bucket"
  value       = aws_s3_bucket.gold.id
}

output "gold_bucket_arn" {
  description = "ARN of the gold layer S3 bucket"
  value       = aws_s3_bucket.gold.arn
}

output "athena_results_bucket_name" {
  description = "Name of the Athena results S3 bucket"
  value       = aws_s3_bucket.athena_results.id
}

output "athena_workgroup_name" {
  description = "Name of the Athena workgroup"
  value       = aws_athena_workgroup.main.name
}

output "glue_database_bronze" {
  description = "Name of the Glue catalog database for bronze layer"
  value       = aws_glue_catalog_database.bronze.name
}

output "glue_database_silver" {
  description = "Name of the Glue catalog database for silver layer"
  value       = aws_glue_catalog_database.silver.name
}

output "glue_database_gold" {
  description = "Name of the Glue catalog database for gold layer"
  value       = aws_glue_catalog_database.gold.name
}

output "glue_crawler_bronze" {
  description = "Name of the Glue crawler for bronze layer"
  value       = aws_glue_crawler.bronze.name
}

output "glue_crawler_silver" {
  description = "Name of the Glue crawler for silver layer"
  value       = aws_glue_crawler.silver.name
}

output "glue_crawler_gold" {
  description = "Name of the Glue crawler for gold layer"
  value       = aws_glue_crawler.gold.name
}

output "glue_crawler_role_arn" {
  description = "ARN of the IAM role used by Glue crawlers"
  value       = aws_iam_role.glue_crawler.arn
}

output "sns_topic_cost_alerts" {
  description = "ARN of the SNS topic for cost alerts"
  value       = aws_sns_topic.cost_alerts.arn
}

output "aws_account_id" {
  description = "AWS Account ID"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "AWS Region"
  value       = data.aws_region.current.name
}

#############################################
# Helpful Commands
#############################################

output "helpful_commands" {
  description = "Helpful AWS CLI commands for using the infrastructure"
  value = {
    list_bronze_data        = "aws s3 ls s3://${aws_s3_bucket.bronze.id}/"
    list_silver_data        = "aws s3 ls s3://${aws_s3_bucket.silver.id}/"
    list_gold_data          = "aws s3 ls s3://${aws_s3_bucket.gold.id}/"
    list_glue_tables_bronze = "aws glue get-tables --database-name ${aws_glue_catalog_database.bronze.name}"
    run_crawler_bronze      = "aws glue start-crawler --name ${aws_glue_crawler.bronze.name}"
    query_athena            = "aws athena start-query-execution --query-string 'SELECT * FROM ${aws_glue_catalog_database.bronze.name}.your_table LIMIT 10;' --result-configuration 'OutputLocation=s3://${aws_s3_bucket.athena_results.id}/results/' --work-group ${aws_athena_workgroup.main.name}"
  }
}

output "athena_console_url" {
  description = "URL to Athena console"
  value       = "https://console.aws.amazon.com/athena/home?region=${data.aws_region.current.name}#/query-editor"
}

output "glue_console_url" {
  description = "URL to Glue console"
  value       = "https://console.aws.amazon.com/glue/home?region=${data.aws_region.current.name}"
}

#############################################
# Step Functions Outputs
#############################################

output "step_functions_arn" {
  description = "ARN of the Step Functions state machine"
  value       = aws_sfn_state_machine.npi_extraction_pipeline.arn
}

output "step_functions_name" {
  description = "Name of the Step Functions state machine"
  value       = aws_sfn_state_machine.npi_extraction_pipeline.name
}

output "step_functions_console_url" {
  description = "URL to Step Functions console"
  value       = "https://console.aws.amazon.com/states/home?region=${data.aws_region.current.name}#/statemachines/view/${aws_sfn_state_machine.npi_extraction_pipeline.arn}"
}

output "eventbridge_schedule_rule" {
  description = "EventBridge rule for scheduled extraction"
  value       = aws_cloudwatch_event_rule.weekly_extraction.name
}


# ============================================
# AWS Step Functions for NPI Data Extraction
# Orchestrates Lambda batches to extract all dentist data
# ============================================

# IAM Role for Step Functions
resource "aws_iam_role" "step_functions_role" {
  name = "${var.project_name}-step-functions-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "states.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.project_name}-step-functions-role"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# IAM Policy for Step Functions to invoke Lambda
resource "aws_iam_role_policy" "step_functions_lambda_policy" {
  name = "${var.project_name}-step-functions-lambda-policy"
  role = aws_iam_role.step_functions_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = "arn:aws:lambda:${var.aws_region}:${data.aws_caller_identity.current.account_id}:function:npi-dentist-extractor"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogDelivery",
          "logs:GetLogDelivery",
          "logs:UpdateLogDelivery",
          "logs:DeleteLogDelivery",
          "logs:ListLogDeliveries",
          "logs:PutResourcePolicy",
          "logs:DescribeResourcePolicies",
          "logs:DescribeLogGroups"
        ]
        Resource = "*"
      }
    ]
  })
}

# Step Functions State Machine
resource "aws_sfn_state_machine" "npi_extraction_pipeline" {
  name     = "${var.project_name}-extraction-pipeline"
  role_arn = aws_iam_role.step_functions_role.arn

  definition = jsonencode({
    Comment = "NPI Dentist Data Extraction Pipeline - Processes batches until all data is extracted"
    StartAt = "ExtractBatch"
    States = {
      ExtractBatch = {
        Type     = "Task"
        Resource = "arn:aws:states:::lambda:invoke"
        Parameters = {
          FunctionName = "npi-dentist-extractor"
          Payload = {
            "skip.$"         = "$.skip"
            "batch_number.$" = "$.batch_number"
            "bucket.$"       = "$.bucket"
            "prefix.$"       = "$.prefix"
          }
        }
        ResultSelector = {
          "statusCode.$"       = "$.Payload.statusCode"
          "message.$"          = "$.Payload.message"
          "batch_number.$"     = "$.Payload.batch_number"
          "records_in_batch.$" = "$.Payload.records_in_batch"
          "s3_key.$"           = "$.Payload.s3_key"
          "has_more.$"         = "$.Payload.has_more"
          "next_skip.$"        = "$.Payload.next_skip"
        }
        Retry = [
          {
            ErrorEquals = [
              "Lambda.ServiceException",
              "Lambda.AWSLambdaException",
              "Lambda.SdkClientException",
              "Lambda.TooManyRequestsException"
            ]
            IntervalSeconds = 30
            MaxAttempts     = 3
            BackoffRate     = 2.0
          }
        ]
        Catch = [
          {
            ErrorEquals = ["States.ALL"]
            ResultPath  = "$.error"
            Next        = "ExtractFailed"
          }
        ]
        Next = "CheckIfMoreData"
      }
      CheckIfMoreData = {
        Type = "Choice"
        Choices = [
          {
            Variable      = "$.has_more"
            BooleanEquals = true
            Next          = "WaitBetweenBatches"
          }
        ]
        Default = "ExtractComplete"
      }
      WaitBetweenBatches = {
        Type    = "Wait"
        Seconds = 5
        Next    = "PrepareNextBatch"
      }
      PrepareNextBatch = {
        Type = "Pass"
        Parameters = {
          "skip.$"         = "$.next_skip"
          "batch_number.$" = "States.MathAdd($.batch_number, 1)"
          "bucket.$"       = "$.bucket"
          "prefix.$"       = "$.prefix"
        }
        Next = "ExtractBatch"
      }
      ExtractComplete = {
        Type    = "Succeed"
        Comment = "All dentist data has been extracted successfully"
      }
      ExtractFailed = {
        Type  = "Fail"
        Cause = "Lambda execution failed"
        Error = "ExtractionError"
      }
    }
  })

  logging_configuration {
    log_destination        = "${aws_cloudwatch_log_group.step_functions_logs.arn}:*"
    include_execution_data = true
    level                  = "ALL"
  }

  tags = {
    Name        = "${var.project_name}-extraction-pipeline"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# CloudWatch Log Group for Step Functions
resource "aws_cloudwatch_log_group" "step_functions_logs" {
  name              = "/aws/states/${var.project_name}-extraction-pipeline"
  retention_in_days = 7

  tags = {
    Name        = "${var.project_name}-step-functions-logs"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# EventBridge Rule for Scheduled Execution (Optional - Weekly)
resource "aws_cloudwatch_event_rule" "weekly_extraction" {
  name                = "${var.project_name}-weekly-extraction"
  description         = "Trigger NPI dentist data extraction every week"
  schedule_expression = "cron(0 2 ? * MON *)" # Every Monday at 2 AM UTC
  state               = "DISABLED"            # Disabled by default - enable when ready

  tags = {
    Name        = "${var.project_name}-weekly-extraction"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# EventBridge Target
resource "aws_cloudwatch_event_target" "step_functions_target" {
  rule     = aws_cloudwatch_event_rule.weekly_extraction.name
  arn      = aws_sfn_state_machine.npi_extraction_pipeline.arn
  role_arn = aws_iam_role.eventbridge_step_functions_role.arn

  input = jsonencode({
    skip         = 0
    batch_number = 1
    bucket       = aws_s3_bucket.bronze.id
    prefix       = "npi_dentists"
  })
}

# IAM Role for EventBridge to trigger Step Functions
resource "aws_iam_role" "eventbridge_step_functions_role" {
  name = "${var.project_name}-eventbridge-stepfunctions-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.project_name}-eventbridge-role"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# IAM Policy for EventBridge to start Step Functions
resource "aws_iam_role_policy" "eventbridge_step_functions_policy" {
  name = "${var.project_name}-eventbridge-stepfunctions-policy"
  role = aws_iam_role.eventbridge_step_functions_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "states:StartExecution"
        ]
        Resource = aws_sfn_state_machine.npi_extraction_pipeline.arn
      }
    ]
  })
}


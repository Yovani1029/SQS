variable "project_name"            { type = string }
variable "environment"             { type = string }
variable "dynamodb_table_name"     { type = string }
variable "start_payment_queue_arn" { type = string }
variable "check_balance_queue_arn" { type = string }
variable "transaction_queue_arn"   { type = string }
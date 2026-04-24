module "dynamodb" {
  source              = "./modules/dynamodb"
  project_name        = var.project_name
  environment         = var.environment
  dynamodb_table_name = var.dynamodb_table_name
}

module "queues" {
  source       = "./modules/queues"
  project_name = var.project_name
  environment  = var.environment
}

module "iam" {
  source                  = "./modules/iam"
  project_name            = var.project_name
  environment             = var.environment
  dynamodb_table_name     = var.dynamodb_table_name
  start_payment_queue_arn = module.queues.start_payment_queue_arn
  check_balance_queue_arn = module.queues.check_balance_queue_arn
  transaction_queue_arn   = module.queues.transaction_queue_arn
}

# ── Lambda start-payment ──────────────────────────────────
data "archive_file" "start_payment" {
  type        = "zip"
  source_dir  = "${path.module}/../src/start_payment"
  output_path = "${path.module}/../src/start_payment/start_payment.zip"
}

resource "aws_lambda_function" "start_payment" {
  function_name    = "${var.project_name}-${var.environment}-start-payment"
  role             = module.iam.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  filename         = data.archive_file.start_payment.output_path
  source_code_hash = data.archive_file.start_payment.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      DYNAMODB_TABLE          = var.dynamodb_table_name
      CHECK_BALANCE_QUEUE_URL = module.queues.check_balance_queue_url
    }
  }
}

resource "aws_lambda_event_source_mapping" "start_payment" {
  event_source_arn = module.queues.start_payment_queue_arn
  function_name    = aws_lambda_function.start_payment.arn
  batch_size       = 1
}

# ── Lambda check-balance ──────────────────────────────────
data "archive_file" "check_balance" {
  type        = "zip"
  source_dir  = "${path.module}/../src/check_balance"
  output_path = "${path.module}/../src/check_balance/check_balance.zip"
}

resource "aws_lambda_function" "check_balance" {
  function_name    = "${var.project_name}-${var.environment}-check-balance"
  role             = module.iam.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  filename         = data.archive_file.check_balance.output_path
  source_code_hash = data.archive_file.check_balance.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      DYNAMODB_TABLE            = var.dynamodb_table_name
      TRANSACTION_QUEUE_URL     = module.queues.transaction_queue_url
      FIRST_CORTE_CARDS_API_URL = var.first_corte_cards_api_url
      FIRST_CORTE_TXN_API_URL   = var.first_corte_api_url
    }
  }
}

resource "aws_lambda_event_source_mapping" "check_balance" {
  event_source_arn = module.queues.check_balance_queue_arn
  function_name    = aws_lambda_function.check_balance.arn
  batch_size       = 1
}

# ── Lambda transaction ────────────────────────────────────
data "archive_file" "transaction" {
  type        = "zip"
  source_dir  = "${path.module}/../src/transaction"
  output_path = "${path.module}/../src/transaction/transaction.zip"
}

resource "aws_lambda_function" "transaction" {
  function_name    = "${var.project_name}-${var.environment}-transaction"
  role             = module.iam.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  filename         = data.archive_file.transaction.output_path
  source_code_hash = data.archive_file.transaction.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      DYNAMODB_TABLE          = var.dynamodb_table_name
      FIRST_CORTE_TXN_API_URL = var.first_corte_api_url
    }
  }
}

resource "aws_lambda_event_source_mapping" "transaction" {
  event_source_arn = module.queues.transaction_queue_arn
  function_name    = aws_lambda_function.transaction.arn
  batch_size       = 1
}





# ── Lambda get-payments ───────────────────────────────────
data "archive_file" "get_payments" {
  type        = "zip"
  source_dir  = "${path.module}/../src/get_payments"
  output_path = "${path.module}/../src/get_payments/get_payments.zip"
}

resource "aws_lambda_function" "get_payments" {
  function_name    = "${var.project_name}-${var.environment}-get-payments"
  role             = module.iam.lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  filename         = data.archive_file.get_payments.output_path
  source_code_hash = data.archive_file.get_payments.output_base64sha256
  timeout          = 30

  environment {
    variables = {
      DYNAMODB_TABLE = var.dynamodb_table_name
    }
  }
}

# ── API Gateway ───────────────────────────────────────────
resource "aws_api_gateway_rest_api" "main" {
  name = "${var.project_name}-${var.environment}-api"
}

resource "aws_api_gateway_resource" "payments" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "payments"
}

resource "aws_api_gateway_resource" "payments_user_id" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.payments.id
  path_part   = "{userId}"
}

# GET /payments/{userId}
resource "aws_api_gateway_method" "get_payments" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.payments_user_id.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "get_payments" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.payments_user_id.id
  http_method             = aws_api_gateway_method.get_payments.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.get_payments.invoke_arn
}

# OPTIONS /payments/{userId} (CORS preflight)
resource "aws_api_gateway_method" "options_payments" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  resource_id   = aws_api_gateway_resource.payments_user_id.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "options_payments" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.payments_user_id.id
  http_method = aws_api_gateway_method.options_payments.http_method
  type        = "MOCK"
  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "options_payments_200" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.payments_user_id.id
  http_method = aws_api_gateway_method.options_payments.http_method
  status_code = "200"
  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Origin"  = true
  }
}

resource "aws_api_gateway_integration_response" "options_payments" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.payments_user_id.id
  http_method = aws_api_gateway_method.options_payments.http_method
  status_code = aws_api_gateway_method_response.options_payments_200.status_code
  response_parameters = {
    "method.response.header.Access-Control-Allow-Headers" = "'Content-Type,Authorization'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,OPTIONS'"
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
  }
  depends_on = [aws_api_gateway_integration.options_payments]
}

# Lambda permission
resource "aws_lambda_permission" "apigw_get_payments" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.get_payments.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

# Deploy
resource "aws_api_gateway_deployment" "main" {
  depends_on = [
    aws_api_gateway_integration.get_payments,
    aws_api_gateway_integration.options_payments,
  ]
  rest_api_id = aws_api_gateway_rest_api.main.id
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "main" {
  deployment_id = aws_api_gateway_deployment.main.id
  rest_api_id   = aws_api_gateway_rest_api.main.id
  stage_name    = var.environment
}

output "payments_api_url" {
  value = "${aws_api_gateway_stage.main.invoke_url}/payments"
}
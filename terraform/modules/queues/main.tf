# ── DLQs ─────────────────────────────────────────────────
resource "aws_sqs_queue" "start_payment_dlq" {
  name                      = "${var.project_name}-${var.environment}-start-payment-dlq"
  message_retention_seconds = 1209600
}

resource "aws_sqs_queue" "check_balance_dlq" {
  name                      = "${var.project_name}-${var.environment}-check-balance-dlq"
  message_retention_seconds = 1209600
}

resource "aws_sqs_queue" "transaction_dlq" {
  name                      = "${var.project_name}-${var.environment}-transaction-dlq"
  message_retention_seconds = 1209600
}

# ── Colas principales ─────────────────────────────────────
resource "aws_sqs_queue" "start_payment" {
  name                      = "${var.project_name}-${var.environment}-start-payment-sqs"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 86400

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.start_payment_dlq.arn
    maxReceiveCount     = 3
  })
}

resource "aws_sqs_queue" "check_balance" {
  name                      = "${var.project_name}-${var.environment}-check-balance-sqs"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 86400

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.check_balance_dlq.arn
    maxReceiveCount     = 3
  })
}

resource "aws_sqs_queue" "transaction" {
  name                      = "${var.project_name}-${var.environment}-transaction-sqs"
  visibility_timeout_seconds = 60
  message_retention_seconds  = 86400

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.transaction_dlq.arn
    maxReceiveCount     = 3
  })
}
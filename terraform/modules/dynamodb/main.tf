resource "aws_dynamodb_table" "payment" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "traceId"

  attribute {
    name = "traceId"
    type = "S"
  }

  # Agregar este atributo para el GSI
  attribute {
    name = "userId"
    type = "S"
  }

  # GSI para consultar por userId
  global_secondary_index {
    name            = "userId-index"
    hash_key        = "userId"
    projection_type = "ALL"
  }

  tags = {
    Name        = var.dynamodb_table_name
    Environment = var.environment
  }
}
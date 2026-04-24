variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "parcial2"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "first_corte_api_url" {
  description = "URL base del API del primer corte"
  type        = string
}

variable "first_corte_cards_api_url" {
  description = "URL base del API de tarjetas del primer corte"
  type        = string
}

variable "dynamodb_table_name" {
  description = "Nombre de la tabla DynamoDB"
  type        = string
  default     = "payment"
}
output "start_payment_queue_url" {
  value = module.queues.start_payment_queue_url
}

output "check_balance_queue_url" {
  value = module.queues.check_balance_queue_url
}

output "transaction_queue_url" {
  value = module.queues.transaction_queue_url
}

output "dynamodb_table_name" {
  value = module.dynamodb.table_name
}
output "table_name" {
  description = "Created user table name"
  value       = aws_dynamodb_table.user.name
}

output "table_arn" {
  description = "Table ARN"
  value       = aws_dynamodb_table.user.arn
}

output "gsi_group_cognito_index" {
  description = "GSI name — lookup users by group (groupId + cognito_sub)"
  value       = "groupId-cognito_sub-index"
}

output "gsi_group_member_number_index" {
  description = "GSI name — lookup by group + member number (groupId + memberNumber)"
  value       = "groupId-memberNumber-index"
}

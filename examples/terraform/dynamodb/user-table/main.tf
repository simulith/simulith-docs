# User table: user records synced from Cognito.
# PK: cognito_sub (Cognito user UUID). GSIs: look up users by group.
# Do NOT store passwords or tokens.
#
# Same module on Simulith (use_simulith_endpoint=true) and AWS (false).
# Local dev: environment=dev turns PITR and deletion protection off (terraform destroy works).
resource "aws_dynamodb_table" "user" {
  name         = local.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "cognito_sub"

  attribute {
    name = "cognito_sub"
    type = "S"
  }

  attribute {
    name = "groupId"
    type = "S"
  }

  attribute {
    name = "memberNumber"
    type = "S"
  }

  global_secondary_index {
    name            = "groupId-cognito_sub-index"
    hash_key        = "groupId"
    range_key       = "cognito_sub"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "groupId-memberNumber-index"
    hash_key        = "groupId"
    range_key       = "memberNumber"
    projection_type = "ALL"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = local.is_prod
  }

  deletion_protection_enabled = local.is_prod

  tags = {
    Name        = "${var.project_name}-user"
    Environment = local.environment
    ManagedBy   = "terraform"
    Purpose     = "user-data-cognito-sync"
  }
}

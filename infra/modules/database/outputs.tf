output "db_endpoint"      { value = aws_db_instance.main.address }
output "db_name"          { value = aws_db_instance.main.db_name }
output "db_secret_arn"    { value = aws_secretsmanager_secret.db.arn }
output "db_sg_id"         { value = aws_security_group.db.id }

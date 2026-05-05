output "ecr_repository_url"  { value = aws_ecr_repository.app.repository_url }
output "ecs_cluster_name"    { value = aws_ecs_cluster.main.name }
output "ecs_service_name"    { value = aws_ecs_service.app.name }
output "ecs_sg_id"           { value = aws_security_group.ecs.id }
output "alb_dns_name"        { value = aws_lb.main.dns_name }
output "alb_zone_id"         { value = aws_lb.main.zone_id }
output "task_execution_role_arn" { value = aws_iam_role.task_execution.arn }
output "task_role_arn"       { value = aws_iam_role.task.arn }

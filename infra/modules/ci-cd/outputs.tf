output "backend_deploy_role_arn"  { value = aws_iam_role.backend_deploy.arn }
output "frontend_deploy_role_arn" {
  value = length(aws_iam_role.frontend_deploy) > 0 ? aws_iam_role.frontend_deploy[0].arn : ""
}
output "oidc_provider_arn" { value = aws_iam_openid_connect_provider.github.arn }

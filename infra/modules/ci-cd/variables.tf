variable "project_name"         { type = string }
variable "environment"          { type = string }
variable "aws_account_id"       { type = string }
variable "github_org"           { type = string; description = "GitHub username or org (e.g. acme-corp)" }
variable "github_repo"          { type = string; description = "Repository name (e.g. my-app)" }
variable "ecr_repository_arn"   { type = string }
variable "ecs_cluster_name"     { type = string }
variable "ecs_service_name"     { type = string }
variable "task_execution_role_arn" { type = string }

# Optional — only needed when a frontend S3/CloudFront is present
variable "s3_bucket_arn"        { type = string; default = "" }
variable "cloudfront_dist_id"   { type = string; default = "" }

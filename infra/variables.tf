variable "project_name"   { type = string }
variable "environment"    { type = string; default = "prod" }
variable "aws_region"     { type = string; default = "us-east-1" }
variable "aws_account_id" { type = string }
variable "github_org"     { type = string; description = "GitHub username or org" }
variable "github_repo"    { type = string; description = "Repository name" }

variable "db_instance_class" { type = string; default = "db.t3.micro" }
variable "multi_az"          { type = bool;   default = false }

variable "container_port"    { type = number; default = 8080 }
variable "cpu"               { type = number; default = 256 }
variable "memory"            { type = number; default = 512 }
variable "desired_count"     { type = number; default = 1 }
variable "health_check_path" { type = string; default = "/actuator/health" }

variable "project_name"       { type = string }
variable "environment"        { type = string }
variable "aws_region"         { type = string }
variable "vpc_id"             { type = string }
variable "public_subnet_ids"  { type = list(string) }
variable "private_subnet_ids" { type = list(string) }
variable "vpc_cidr"           { type = string }
variable "db_secret_arn"      { type = string }
variable "container_port"     { type = number; default = 8080 }
variable "cpu"                { type = number; default = 256 }
variable "memory"             { type = number; default = 512 }
variable "desired_count"      { type = number; default = 1 }
variable "health_check_path"  { type = string; default = "/health" }
variable "image_tag"          { type = string; default = "latest" }

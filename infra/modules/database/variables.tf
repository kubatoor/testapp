variable "project_name"       { type = string }
variable "environment"        { type = string }
variable "vpc_id"             { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "ecs_sg_id"          { type = string; description = "ECS tasks security group — allowed to reach the DB" }
variable "db_name"            { type = string; default = "app" }
variable "db_instance_class"  { type = string; default = "db.t3.micro" }
variable "multi_az"           { type = bool;   default = false }

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws    = { source = "hashicorp/aws";    version = "~> 5.0" }
    random = { source = "hashicorp/random"; version = "~> 3.0" }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags { tags = { Project = var.project_name; Environment = var.environment; ManagedBy = "terraform" } }
}

module "networking" {
  source       = "./modules/networking"
  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
}

module "backend" {
  source             = "./modules/backend-service"
  project_name       = var.project_name
  environment        = var.environment
  aws_region         = var.aws_region
  vpc_id             = module.networking.vpc_id
  vpc_cidr           = module.networking.vpc_cidr
  public_subnet_ids  = module.networking.public_subnet_ids
  private_subnet_ids = module.networking.private_subnet_ids
  db_secret_arn      = module.database.db_secret_arn
  container_port     = var.container_port
  cpu                = var.cpu
  memory             = var.memory
  desired_count      = var.desired_count
  health_check_path  = var.health_check_path
}

module "database" {
  source             = "./modules/database"
  project_name       = var.project_name
  environment        = var.environment
  vpc_id             = module.networking.vpc_id
  private_subnet_ids = module.networking.private_subnet_ids
  ecs_sg_id          = module.backend.ecs_sg_id
  db_instance_class  = var.db_instance_class
  multi_az           = var.multi_az
}

module "frontend" {
  source       = "./modules/frontend-hosting"
  project_name = var.project_name
  environment  = var.environment
}

module "cicd" {
  source                  = "./modules/ci-cd"
  project_name            = var.project_name
  environment             = var.environment
  aws_account_id          = var.aws_account_id
  github_org              = var.github_org
  github_repo             = var.github_repo
  ecr_repository_arn      = module.backend.ecr_repository_url != "" ? "arn:aws:ecr:${var.aws_region}:${var.aws_account_id}:repository/${var.project_name}-${var.environment}" : ""
  ecs_cluster_name        = module.backend.ecs_cluster_name
  ecs_service_name        = module.backend.ecs_service_name
  task_execution_role_arn = module.backend.task_execution_role_arn
  s3_bucket_arn           = module.frontend.s3_bucket_arn
  cloudfront_dist_id      = module.frontend.cloudfront_dist_id
}

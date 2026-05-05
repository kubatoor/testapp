locals {
  name_prefix       = "${var.project_name}-${var.environment}"
  has_frontend      = var.s3_bucket_arn != ""
  oidc_provider_url = "token.actions.githubusercontent.com"
}

# ── GitHub OIDC Provider ──────────────────────────────────────────────────────
# One per AWS account — use data source if it already exists.

data "aws_iam_openid_connect_provider" "github" {
  count = 0  # set to 1 if provider already exists in your account
  url   = "https://${local.oidc_provider_url}"
}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://${local.oidc_provider_url}"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

# ── Backend deploy role (ECR push + ECS update) ───────────────────────────────

data "aws_iam_policy_document" "github_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringLike"
      variable = "${local.oidc_provider_url}:sub"
      values   = ["repo:${var.github_org}/${var.github_repo}:*"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_provider_url}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backend_deploy" {
  name               = "${local.name_prefix}-backend-deploy"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
  tags               = { Name = "${local.name_prefix}-backend-deploy" }
}

resource "aws_iam_role_policy" "backend_deploy" {
  name = "backend-deploy-policy"
  role = aws_iam_role.backend_deploy.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRAuth"
        Effect = "Allow"
        Action = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "ECRPush"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = var.ecr_repository_arn
      },
      {
        Sid    = "ECSUpdate"
        Effect = "Allow"
        Action = [
          "ecs:DescribeServices",
          "ecs:UpdateService",
          "ecs:DescribeTaskDefinition",
          "ecs:RegisterTaskDefinition",
        ]
        Resource = "*"
      },
      {
        Sid    = "IAMPassRole"
        Effect = "Allow"
        Action = ["iam:PassRole"]
        Resource = var.task_execution_role_arn
      }
    ]
  })
}

# ── Frontend deploy role (S3 sync + CloudFront invalidate) ────────────────────

resource "aws_iam_role" "frontend_deploy" {
  count = local.has_frontend ? 1 : 0

  name               = "${local.name_prefix}-frontend-deploy"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
  tags               = { Name = "${local.name_prefix}-frontend-deploy" }
}

resource "aws_iam_role_policy" "frontend_deploy" {
  count = local.has_frontend ? 1 : 0

  name = "frontend-deploy-policy"
  role = aws_iam_role.frontend_deploy[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "S3Sync"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = [var.s3_bucket_arn, "${var.s3_bucket_arn}/*"]
      },
      {
        Sid      = "CloudFrontInvalidate"
        Effect   = "Allow"
        Action   = ["cloudfront:CreateInvalidation"]
        Resource = "arn:aws:cloudfront::${var.aws_account_id}:distribution/${var.cloudfront_dist_id}"
      }
    ]
  })
}

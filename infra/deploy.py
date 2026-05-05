#!/usr/bin/env python3
"""
Deploy CLI for projects scaffolded with claude-code-scaffolder.

Usage (from inside your project's infra/ directory):
    python deploy.py init         # terraform init
    python deploy.py plan         # terraform plan
    python deploy.py infra        # terraform apply (provision AWS)
    python deploy.py backend      # build + push Docker image + update ECS
    python deploy.py frontend     # sync Flutter web build to S3 + invalidate CDN
    python deploy.py all          # backend + frontend
    python deploy.py destroy      # terraform destroy (tears down everything)
    python deploy.py status       # show running services and URLs
    python deploy.py logs         # tail ECS logs in CloudWatch
    python deploy.py ci-setup     # print GitHub secrets needed for CI/CD
"""

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path


# ── Helpers ───────────────────────────────────────────────────────────────────

def run(cmd: list[str], check: bool = True, capture: bool = False, **kwargs):
    if not capture:
        print(f"\n$ {' '.join(cmd)}")
    result = subprocess.run(cmd, check=check, capture_output=capture, text=True, **kwargs)
    return result


def tf_output(key: str) -> str:
    """Read a Terraform output value."""
    result = run(["terraform", "output", "-raw", key], capture=True, check=False)
    if result.returncode != 0:
        return ""
    return result.stdout.strip()


def require_tool(name: str) -> None:
    result = subprocess.run(["which", name], capture_output=True)
    if result.returncode != 0:
        print(f"❌  '{name}' is not installed or not on PATH.")
        sys.exit(1)


def detect_stack() -> str:
    """Infer stack from project directory structure (one level up from infra/)."""
    project_root = Path.cwd().parent
    if (project_root / "backend" / "build.gradle").exists():
        return "spring-flutter"
    if (project_root / "go.mod").exists():
        return "go"
    if (project_root / "package.json").exists():
        return "node-react"
    return "custom"


def infra_dir() -> Path:
    """Return the infra/ directory (current dir if already in it)."""
    if Path("main.tf").exists():
        return Path(".")
    if (Path("infra") / "main.tf").exists():
        return Path("infra")
    print("❌  Cannot find main.tf. Run this from inside infra/ or the project root.")
    sys.exit(1)


# ── Commands ──────────────────────────────────────────────────────────────────

def cmd_init(args):
    require_tool("terraform")
    d = infra_dir()
    print("\n📦 Initialising Terraform...")
    run(["terraform", f"-chdir={d}", "init"])


def cmd_plan(args):
    require_tool("terraform")
    d = infra_dir()
    tfvars = d / "terraform.tfvars"
    extra = [f"-var-file={tfvars}"] if tfvars.exists() else []
    run(["terraform", f"-chdir={d}", "plan"] + extra)


def cmd_infra(args):
    require_tool("terraform")
    d = infra_dir()
    tfvars = d / "terraform.tfvars"
    extra = [f"-var-file={tfvars}"] if tfvars.exists() else []
    print("\n🏗️  Applying Terraform (this takes ~5-10 minutes the first time)...")
    run(["terraform", f"-chdir={d}", "apply", "-auto-approve"] + extra)
    print("\n✅  Infrastructure ready. Run `python deploy.py status` to see URLs.")


def cmd_backend(args):
    """Build Docker image, push to ECR, force-deploy ECS service."""
    for tool in ["docker", "aws"]:
        require_tool(tool)

    d = infra_dir()
    stack = detect_stack()

    ecr_url = tf_output("ecr_repository_url") if not args.ecr else args.ecr
    cluster  = tf_output("ecs_cluster_name")  if not args.cluster  else args.cluster
    service  = tf_output("ecs_service_name")  if not args.service   else args.service

    if not ecr_url:
        print("❌  Cannot determine ECR URL. Pass --ecr or run `terraform apply` first.")
        sys.exit(1)

    aws_region = _aws_region()
    image_tag  = args.tag or _git_sha()
    image_uri  = f"{ecr_url}:{image_tag}"

    # Dockerfile location
    if stack == "spring-flutter":
        build_context = "../backend"
    else:
        build_context = ".."

    print(f"\n🐳  Building Docker image ({image_tag})...")
    run(["docker", "build", "-t", image_uri, "-t", f"{ecr_url}:latest", build_context])

    print("\n🔑  Authenticating with ECR...")
    account_id = ecr_url.split(".")[0]
    run(["aws", "ecr", "get-login-password", "--region", aws_region],
        capture=True)  # just check it works
    token = subprocess.run(
        ["aws", "ecr", "get-login-password", "--region", aws_region],
        capture_output=True, text=True, check=True
    ).stdout.strip()
    run(["docker", "login", "--username", "AWS", "--password-stdin",
         f"{account_id}.dkr.ecr.{aws_region}.amazonaws.com"],
        input=token)  # subprocess doesn't pipe stdin, use Popen for real usage
    # Simpler: use aws ecr get-login-password | docker login
    subprocess.run(
        f"aws ecr get-login-password --region {aws_region} | "
        f"docker login --username AWS --password-stdin "
        f"{account_id}.dkr.ecr.{aws_region}.amazonaws.com",
        shell=True, check=True
    )

    print("\n📤  Pushing image to ECR...")
    run(["docker", "push", image_uri])
    run(["docker", "push", f"{ecr_url}:latest"])

    print("\n🚀  Updating ECS service...")
    run(["aws", "ecs", "update-service",
         "--cluster", cluster,
         "--service", service,
         "--force-new-deployment",
         "--region", aws_region])

    print("\n⏳  Waiting for service to stabilise...")
    run(["aws", "ecs", "wait", "services-stable",
         "--cluster", cluster,
         "--services", service,
         "--region", aws_region])

    alb = tf_output("alb_dns_name") or tf_output("backend_url")
    print(f"\n✅  Backend deployed!  URL: http://{alb}")


def cmd_frontend(args):
    """Build Flutter web and sync to S3, then invalidate CloudFront."""
    for tool in ["flutter", "aws"]:
        require_tool(tool)

    d = infra_dir()
    bucket   = tf_output("s3_bucket_name")     if not args.bucket  else args.bucket
    dist_id  = tf_output("cloudfront_dist_id") if not args.dist_id else args.dist_id
    cdn_url  = tf_output("cloudfront_domain_name")

    if not bucket:
        print("❌  Cannot determine S3 bucket. Pass --bucket or run `terraform apply` first.")
        sys.exit(1)

    print("\n🏗️  Building Flutter web...")
    run(["flutter", "build", "web", "--release", "--base-href", "/"],
        cwd=Path("..") / "frontend")

    build_dir = Path("..") / "frontend" / "build" / "web"
    aws_region = _aws_region()

    print(f"\n📤  Syncing to s3://{bucket}...")
    run(["aws", "s3", "sync", str(build_dir), f"s3://{bucket}",
         "--delete",
         "--cache-control", "public, max-age=31536000, immutable",
         "--exclude", "index.html",
         "--region", aws_region])
    run(["aws", "s3", "cp", str(build_dir / "index.html"), f"s3://{bucket}/index.html",
         "--cache-control", "no-cache, no-store, must-revalidate",
         "--region", aws_region])

    if dist_id:
        print("\n🔄  Invalidating CloudFront cache...")
        run(["aws", "cloudfront", "create-invalidation",
             "--distribution-id", dist_id,
             "--paths", "/*"])

    print(f"\n✅  Frontend deployed!  URL: https://{cdn_url}")


def cmd_all(args):
    cmd_backend(args)
    cmd_frontend(args)


def cmd_destroy(args):
    require_tool("terraform")
    d = infra_dir()
    print("\n⚠️  This will destroy ALL infrastructure. Data will be lost.")
    confirm = input("Type 'yes' to confirm: ").strip()
    if confirm != "yes":
        print("Aborted.")
        return
    tfvars = d / "terraform.tfvars"
    extra = [f"-var-file={tfvars}"] if tfvars.exists() else []
    run(["terraform", f"-chdir={d}", "destroy", "-auto-approve"] + extra)


def cmd_status(args):
    require_tool("aws")
    cluster = tf_output("ecs_cluster_name")
    service = tf_output("ecs_service_name")
    aws_region = _aws_region()

    if not cluster:
        print("❌  No Terraform outputs found. Have you run `python deploy.py infra`?")
        sys.exit(1)

    result = run(["aws", "ecs", "describe-services",
                  "--cluster", cluster,
                  "--services", service,
                  "--region", aws_region], capture=True)
    data = json.loads(result.stdout)
    svc = data["services"][0] if data.get("services") else {}

    running  = svc.get("runningCount", "?")
    desired  = svc.get("desiredCount", "?")
    status   = svc.get("status", "?")
    backend  = tf_output("backend_url") or tf_output("alb_dns_name")
    frontend = tf_output("frontend_url") or tf_output("cloudfront_domain_name")

    print(f"\n{'─'*50}")
    print(f"  ECS service : {service}")
    print(f"  Status      : {status}")
    print(f"  Running     : {running}/{desired} tasks")
    if backend:
        print(f"  Backend URL : {backend}")
    if frontend:
        print(f"  Frontend URL: {frontend}")
    print(f"{'─'*50}")


def cmd_logs(args):
    require_tool("aws")
    cluster    = tf_output("ecs_cluster_name")
    log_group  = f"/ecs/{cluster}"
    aws_region = _aws_region()

    run(["aws", "logs", "tail", log_group,
         "--follow",
         "--region", aws_region])


def cmd_ci_setup(args):
    """Print all GitHub secrets needed for CI/CD workflows."""
    ecr_url   = tf_output("ecr_repository_url")
    cluster   = tf_output("ecs_cluster_name")
    service   = tf_output("ecs_service_name")
    alb       = tf_output("alb_dns_name") or tf_output("backend_url")
    backend_role  = tf_output("backend_deploy_role_arn")
    frontend_role = tf_output("frontend_deploy_role_arn")
    bucket        = tf_output("s3_bucket_name")
    dist_id       = tf_output("cloudfront_dist_id")
    cdn_domain    = tf_output("cloudfront_domain_name")
    aws_region    = _aws_region()

    # Parse repo name from ECR URL
    ecr_repo = ecr_url.split("/")[-1] if ecr_url else "<project-env>"

    print("\n" + "═" * 60)
    print("  GitHub Secrets to configure")
    print("  Settings → Secrets and variables → Actions → New secret")
    print("═" * 60)

    secrets = {
        "AWS_REGION":                aws_region,
        "AWS_BACKEND_DEPLOY_ROLE_ARN": backend_role,
        "ECR_REPOSITORY":            ecr_repo,
        "ECS_CLUSTER":               cluster,
        "ECS_SERVICE":               service,
        "ALB_DNS_NAME":              alb,
    }
    if frontend_role:
        secrets["AWS_FRONTEND_DEPLOY_ROLE_ARN"] = frontend_role
    if bucket:
        secrets["S3_BUCKET"] = bucket
    if dist_id:
        secrets["CLOUDFRONT_DIST_ID"] = dist_id
    if cdn_domain:
        secrets["CLOUDFRONT_DOMAIN"] = cdn_domain

    for name, value in secrets.items():
        val = value or "(run terraform apply first)"
        print(f"  {name:<35} {val}")

    print("\n" + "═" * 60)
    print("  After setting secrets, push to main to trigger your first deploy.")
    print("═" * 60 + "\n")


# ── Utilities ─────────────────────────────────────────────────────────────────

def _aws_region() -> str:
    region = os.environ.get("AWS_REGION") or os.environ.get("AWS_DEFAULT_REGION")
    if region:
        return region
    result = subprocess.run(
        ["aws", "configure", "get", "region"],
        capture_output=True, text=True
    )
    return result.stdout.strip() or "us-east-1"


def _git_sha() -> str:
    result = subprocess.run(
        ["git", "rev-parse", "--short", "HEAD"],
        capture_output=True, text=True
    )
    return result.stdout.strip() or "latest"


# ── CLI ───────────────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(
        description="Deploy CLI for claude-code-scaffolder projects",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("init",    help="terraform init")
    sub.add_parser("plan",    help="terraform plan")
    sub.add_parser("infra",   help="terraform apply — provision AWS infrastructure")
    sub.add_parser("destroy", help="terraform destroy — tear down everything")
    sub.add_parser("status",  help="show ECS service status and URLs")
    sub.add_parser("logs",    help="tail ECS CloudWatch logs")
    sub.add_parser("ci-setup", help="print GitHub secrets for CI/CD")

    backend_p = sub.add_parser("backend", help="build + push Docker image + deploy to ECS")
    backend_p.add_argument("--ecr",     help="ECR repository URL (overrides terraform output)")
    backend_p.add_argument("--cluster", help="ECS cluster name")
    backend_p.add_argument("--service", help="ECS service name")
    backend_p.add_argument("--tag",     help="Docker image tag (default: git SHA)")

    frontend_p = sub.add_parser("frontend", help="build Flutter web + S3 sync + CDN invalidate")
    frontend_p.add_argument("--bucket",  help="S3 bucket name (overrides terraform output)")
    frontend_p.add_argument("--dist-id", dest="dist_id", help="CloudFront distribution ID")

    all_p = sub.add_parser("all", help="deploy backend + frontend")
    all_p.add_argument("--tag", help="Docker image tag")

    args = parser.parse_args()

    commands = {
        "init":      cmd_init,
        "plan":      cmd_plan,
        "infra":     cmd_infra,
        "backend":   cmd_backend,
        "frontend":  cmd_frontend,
        "all":       cmd_all,
        "destroy":   cmd_destroy,
        "status":    cmd_status,
        "logs":      cmd_logs,
        "ci-setup":  cmd_ci_setup,
    }

    commands[args.command](args)


if __name__ == "__main__":
    main()

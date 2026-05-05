#!/usr/bin/env bash
# Checks all tools needed to scaffold, provision, and deploy a project.
# Usage: bash scripts/check-prerequisites.sh [--stack spring-flutter|go|node-react]

set -euo pipefail

STACK="${2:-}"
ERRORS=0

red()   { printf '\033[0;31m%s\033[0m\n' "$*"; }
green() { printf '\033[0;32m%s\033[0m\n' "$*"; }
yellow(){ printf '\033[0;33m%s\033[0m\n' "$*"; }

check() {
    local name="$1"
    local cmd="$2"
    local min_version="${3:-}"

    if ! command -v "$name" &>/dev/null; then
        red   "❌  $name — not found"
        ERRORS=$((ERRORS + 1))
        return
    fi

    version=$($cmd 2>&1 | head -1) || true
    green "✓   $name — $version"
}

check_version_gte() {
    local name="$1"
    local actual="$2"
    local required="$3"
    if ! printf '%s\n%s\n' "$required" "$actual" | sort -V -C 2>/dev/null; then
        yellow "⚠️   $name $actual may be too old (need >= $required)"
    fi
}

echo ""
echo "═══════════════════════════════════════════════════"
echo "  Prerequisites check"
echo "═══════════════════════════════════════════════════"
echo ""
echo "── Core tools ──────────────────────────────────────"

# Python
check python3 "python3 --version"
PY_VER=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
check_version_gte python3 "$PY_VER" "3.8"

# Git
check git "git --version"

# Docker
if ! command -v docker &>/dev/null; then
    red "❌  docker — not found"
    ERRORS=$((ERRORS + 1))
elif ! docker info &>/dev/null 2>&1; then
    yellow "⚠️   docker — installed but daemon is not running"
else
    green "✓   docker — $(docker --version)"
fi

# AWS CLI
check aws "aws --version"

# Check AWS credentials
if aws sts get-caller-identity &>/dev/null 2>&1; then
    IDENTITY=$(aws sts get-caller-identity --query 'Arn' --output text 2>/dev/null)
    green "✓   AWS credentials — $IDENTITY"
else
    yellow "⚠️   AWS credentials — not configured (run: aws configure)"
fi

# Terraform
check terraform "terraform version"
TF_VER=$(terraform version -json 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin)['terraform_version'])" 2>/dev/null || terraform version | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
check_version_gte terraform "$TF_VER" "1.5.0"

# GitHub CLI
check gh "gh --version"

echo ""
echo "── Stack-specific tools ─────────────────────────────"

case "$STACK" in
    spring-flutter)
        # Java
        check java "java --version"
        JAVA_VER=$(java -version 2>&1 | grep -oE '"[0-9]+' | tr -d '"' | head -1)
        check_version_gte java "$JAVA_VER" "21"

        # Flutter
        check flutter "flutter --version"
        FLUTTER_VER=$(flutter --version 2>/dev/null | grep -oE 'Flutter [0-9]+\.[0-9]+\.[0-9]+' | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        check_version_gte flutter "$FLUTTER_VER" "3.0.0"
        ;;

    go)
        check go "go version"
        GO_VER=$(go version | grep -oE 'go[0-9]+\.[0-9]+' | tr -d 'go')
        check_version_gte go "$GO_VER" "1.22"
        ;;

    node-react)
        check node "node --version"
        NODE_VER=$(node --version | tr -d 'v')
        check_version_gte node "$NODE_VER" "20.0.0"

        check pnpm "pnpm --version"
        ;;

    "")
        yellow "  (pass --stack spring-flutter|go|node-react for stack-specific checks)"
        ;;

    *)
        yellow "  Unknown stack '$STACK' — skipping stack-specific checks"
        ;;
esac

echo ""
echo "═══════════════════════════════════════════════════"
if [[ $ERRORS -eq 0 ]]; then
    green "  All checks passed — you're ready to go!"
else
    red   "  $ERRORS check(s) failed — install the missing tools and re-run."
fi
echo "═══════════════════════════════════════════════════"
echo ""

exit $ERRORS

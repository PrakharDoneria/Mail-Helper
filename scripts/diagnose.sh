#!/bin/bash
#
# AWS deployment preflight, with optional automatic deployment
#
# Usage: bash scripts/diagnose.sh [--deploy]
#

set -e

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { printf '%b\n' "${GREEN}[✓]${NC} $1"; }
error() { printf '%b\n' "${RED}[✗]${NC} $1"; }
header() {
    printf '\n%b\n%s\n%b\n\n' \
        "${BLUE}========================================${NC}" \
        "$1" \
        "${BLUE}========================================${NC}"
}

AWS_REGION="${AWS_REGION:-ap-south-1}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DEPLOY=0

for arg in "$@"; do
    case "$arg" in
        --deploy) DEPLOY=1 ;;
        *)
            error "Unknown option: $arg"
            echo "Usage: bash scripts/diagnose.sh [--deploy]"
            exit 2
            ;;
    esac
done

header "AWS Deployment Diagnostic"

checks_passed=0
checks_failed=0

# Check required local tools
echo "Checking required tools..."
if command -v aws &> /dev/null; then
    version=$(aws --version 2>&1)
    log "AWS CLI: $version"
    checks_passed=$((checks_passed + 1))
else
    error "AWS CLI not found"
    checks_failed=$((checks_failed + 1))
fi

for tool in node npm python3 git zip timeout; do
    if command -v "$tool" &> /dev/null; then
        log "$tool: available"
        checks_passed=$((checks_passed + 1))
    else
        error "$tool: not found"
        checks_failed=$((checks_failed + 1))
    fi
done

echo ""
echo "Deployment region: $AWS_REGION"

if command -v aws &> /dev/null; then
    if identity=$(aws sts get-caller-identity --query 'Account' --output text --region "$AWS_REGION" 2>&1); then
        log "AWS credentials valid for account $identity"
        checks_passed=$((checks_passed + 1))
    else
        error "AWS credentials or STS access unavailable: $identity"
        checks_failed=$((checks_failed + 1))
    fi
fi

echo ""
header "Diagnosis Summary"

printf 'Checks passed: %b%d%b\n' "$GREEN" "$checks_passed" "$NC"
printf 'Checks failed: %b%d%b\n' "$RED" "$checks_failed" "$NC"
echo ""

if [ $checks_failed -gt 0 ]; then
    error "Preflight failed. See the first failing check above."
    exit 1
fi

log "Preflight passed"
if [ "$DEPLOY" -eq 1 ]; then
    log "Starting automatic deployment in $AWS_REGION"
    AWS_REGION="$AWS_REGION" bash "$PROJECT_ROOT/scripts/auto-deploy.sh"
else
    echo "Preflight only. To run preflight and deploy in one command:"
    echo "  bash scripts/diagnose.sh --deploy"
fi

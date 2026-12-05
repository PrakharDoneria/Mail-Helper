#!/bin/bash
#
# AWS Deployment Diagnostic Script
# Verifies all prerequisites and AWS configuration before running auto-deploy
#
# Usage: bash scripts/diagnose.sh
#

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; }
header() { echo -e "\n${BLUE}========================================${NC}\n$1\n${BLUE}========================================${NC}\n"; }

header "AWS Deployment Diagnostic"

# Count checks
checks_passed=0
checks_failed=0

echo "Checking prerequisites..."
echo ""

# 1. AWS CLI
if command -v aws &> /dev/null; then
    version=$(aws --version 2>&1)
    log "AWS CLI: $version"
    ((checks_passed++))
else
    error "AWS CLI not found"
    echo "   Install from: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
    ((checks_failed++))
fi

# 2. AWS Credentials
if aws sts get-caller-identity &>/dev/null 2>&1; then
    account=$(aws sts get-caller-identity --query Account --output text)
    user=$(aws sts get-caller-identity --query Arn --output text)
    log "AWS Credentials: Configured"
    echo "   Account: $account"
    echo "   User: $user"
    ((checks_passed++))
else
    error "AWS Credentials: Not configured"
    echo "   Run: aws configure"
    ((checks_failed++))
fi

# 3. AWS Region
if command -v aws &> /dev/null; then
    region=$(aws configure get region 2>/dev/null || echo "not set")
    if [ "$region" = "ap-south-1" ] || [ "$region" = "not set" ]; then
        log "AWS Region: $region (using ap-south-1)"
        ((checks_passed++))
    else
        warn "AWS Region: $region (not ap-south-1)"
        echo "   Set to ap-south-1: aws configure set region ap-south-1"
        ((checks_failed++))
    fi
fi

# 4. DynamoDB Access
if command -v aws &> /dev/null; then
    if aws dynamodb list-tables --region ap-south-1 &>/dev/null 2>&1; then
        tables=$(aws dynamodb list-tables --region ap-south-1 --query 'TableNames | length(@)' --output text 2>/dev/null || echo "unknown")
        log "DynamoDB: Accessible ($tables existing tables)"
        ((checks_passed++))
    else
        error "DynamoDB: Not accessible"
        echo "   Check IAM permissions for DynamoDB"
        ((checks_failed++))
    fi
fi

# 5. S3 Access
if command -v aws &> /dev/null; then
    if aws s3 ls &>/dev/null 2>&1; then
        buckets=$(aws s3 ls | wc -l)
        log "S3: Accessible ($buckets buckets)"
        ((checks_passed++))
    else
        error "S3: Not accessible"
        echo "   Check IAM permissions for S3"
        ((checks_failed++))
    fi
fi

# 6. Lambda Access
if command -v aws &> /dev/null; then
    if aws lambda list-functions --region ap-south-1 &>/dev/null 2>&1; then
        functions=$(aws lambda list-functions --region ap-south-1 --query 'Functions | length(@)' --output text 2>/dev/null || echo "unknown")
        log "Lambda: Accessible ($functions existing functions)"
        ((checks_passed++))
    else
        error "Lambda: Not accessible"
        echo "   Check IAM permissions for Lambda"
        ((checks_failed++))
    fi
fi

# 7. Node.js
if command -v node &> /dev/null; then
    version=$(node --version)
    log "Node.js: $version"
    ((checks_passed++))
else
    warn "Node.js: Not found"
    echo "   Install from: https://nodejs.org/"
    ((checks_failed++))
fi

# 8. npm
if command -v npm &> /dev/null; then
    version=$(npm --version)
    log "npm: $version"
    ((checks_passed++))
else
    warn "npm: Not found (usually comes with Node.js)"
    ((checks_failed++))
fi

# 9. Python
if command -v python3 &> /dev/null; then
    version=$(python3 --version)
    log "Python: $version"
    ((checks_passed++))
else
    warn "Python 3: Not found"
    echo "   Install from: https://www.python.org/"
    ((checks_failed++))
fi

# 10. Git
if command -v git &> /dev/null; then
    version=$(git --version)
    log "Git: $version"
    ((checks_passed++))
else
    warn "Git: Not found"
    ((checks_failed++))
fi

# 11. zip
if command -v zip &> /dev/null; then
    version=$(zip --version | head -1)
    log "zip: Available"
    ((checks_passed++))
else
    error "zip: Not found"
    echo "   Install with: apt-get install zip (Linux) or brew install zip (macOS)"
    ((checks_failed++))
fi

echo ""
header "Diagnosis Summary"

echo "Checks passed: ${GREEN}$checks_passed${NC}"
echo "Checks failed: ${RED}$checks_failed${NC}"
echo ""

if [ $checks_failed -eq 0 ]; then
    echo -e "${GREEN}✅ All checks passed! You can now run:${NC}"
    echo "   bash scripts/auto-deploy.sh"
else
    echo -e "${RED}❌ Some checks failed. Fix the issues above and try again.${NC}"
    echo ""
    echo "Common fixes:"
    echo "  1. Install missing tools (Node.js, Python, AWS CLI)"
    echo "  2. Configure AWS: aws configure"
    echo "  3. Set region: aws configure set region ap-south-1"
    echo "  4. Check IAM permissions (see TROUBLESHOOTING.md)"
    echo ""
    echo "For more help, see: TROUBLESHOOTING.md"
fi

echo ""

# Exit with appropriate code
if [ $checks_failed -gt 0 ]; then
    exit 1
else
    exit 0
fi

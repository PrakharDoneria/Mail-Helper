#!/bin/bash
#
# Idempotent AWS CloudShell deployment script for Email Reply Agent
# Provisions infrastructure in ap-south-1 region
#
# Usage: bash deploy-cloudshell.sh
#

set -e

# Configuration
AWS_REGION="ap-south-1"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
PROJECT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BACKEND_DIR="$PROJECT_ROOT/backend"
FRONTEND_DIR="$PROJECT_ROOT/frontend"

# Constants
LAMBDA_FUNCTION_NAME="email-reply-agent-api"
DYNAMODB_THREADS_TABLE="EmailThreads"
DYNAMODB_PREFERENCES_TABLE="UserPreferences"
S3_BUCKET="email-reply-agent-files-${AWS_ACCOUNT_ID}-${AWS_REGION}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# Check prerequisites
log "Checking prerequisites..."
command -v aws >/dev/null 2>&1 || error "AWS CLI not found"
command -v zip >/dev/null 2>&1 || error "zip not found"
command -v node >/dev/null 2>&1 || error "Node.js not found"
aws sts get-caller-identity >/dev/null 2>&1 || error "AWS credentials not configured"
log "Prerequisites OK"

# Create DynamoDB tables
log "Setting up DynamoDB tables..."
aws dynamodb create-table \
  --table-name "$DYNAMODB_THREADS_TABLE" \
  --attribute-definitions AttributeName=threadId,AttributeType=S \
  --key-schema AttributeName=threadId,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region "$AWS_REGION" 2>/dev/null || warn "Table $DYNAMODB_THREADS_TABLE already exists"

aws dynamodb wait table-exists --table-name "$DYNAMODB_THREADS_TABLE" --region "$AWS_REGION"
ttl_status=$(aws dynamodb describe-time-to-live \
  --table-name "$DYNAMODB_THREADS_TABLE" \
  --query 'TimeToLiveDescription.TimeToLiveStatus' \
  --output text \
  --region "$AWS_REGION")
if [[ "$ttl_status" == "DISABLED" ]]; then
  aws dynamodb update-time-to-live \
    --table-name "$DYNAMODB_THREADS_TABLE" \
    --time-to-live-specification Enabled=true,AttributeName=ttl \
    --region "$AWS_REGION" >/dev/null
  log "TTL enabled for $DYNAMODB_THREADS_TABLE"
elif [[ "$ttl_status" == "ENABLED" || "$ttl_status" == "ENABLING" ]]; then
  log "TTL already enabled or enabling for $DYNAMODB_THREADS_TABLE"
else
  error "Unexpected TTL status for $DYNAMODB_THREADS_TABLE: $ttl_status"
fi

aws dynamodb create-table \
  --table-name "$DYNAMODB_PREFERENCES_TABLE" \
  --attribute-definitions AttributeName=userId,AttributeType=S AttributeName=ruleId,AttributeType=S \
  --key-schema AttributeName=userId,KeyType=HASH AttributeName=ruleId,KeyType=RANGE \
  --billing-mode PAY_PER_REQUEST \
  --region "$AWS_REGION" 2>/dev/null || warn "Table $DYNAMODB_PREFERENCES_TABLE already exists"

# Create S3 bucket
log "Setting up S3 bucket..."
aws s3api create-bucket \
  --bucket "$S3_BUCKET" \
  --region "$AWS_REGION" \
  --create-bucket-configuration LocationConstraint="$AWS_REGION" 2>/dev/null || warn "Bucket $S3_BUCKET already exists"

# Block public access
aws s3api put-public-access-block \
  --bucket "$S3_BUCKET" \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
  2>/dev/null || true

# Add lifecycle rule for 7-day expiration
aws s3api put-bucket-lifecycle-configuration \
  --bucket "$S3_BUCKET" \
  --lifecycle-configuration '{
    "Rules": [{
      "Id": "Delete old attachments",
      "Status": "Enabled",
      "Expiration": {"Days": 7},
      "Filter": {"Prefix": "threads/"}
    }]
  }' 2>/dev/null || true

# Create Lambda IAM role
log "Setting up Lambda IAM role..."
ROLE_NAME="${LAMBDA_FUNCTION_NAME}-role"
ROLE_ARN="arn:aws:iam::${AWS_ACCOUNT_ID}:role/${ROLE_NAME}"

aws iam create-role \
  --role-name "$ROLE_NAME" \
  --assume-role-policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Principal": {"Service": "lambda.amazonaws.com"},
      "Action": "sts:AssumeRole"
    }]
  }' 2>/dev/null || warn "Role $ROLE_NAME already exists"

# Attach DynamoDB policy
aws iam put-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-name "dynamodb-access" \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [{
      \"Effect\": \"Allow\",
      \"Action\": [\"dynamodb:*\"],
      \"Resource\": [
        \"arn:aws:dynamodb:${AWS_REGION}:${AWS_ACCOUNT_ID}:table/${DYNAMODB_THREADS_TABLE}*\",
        \"arn:aws:dynamodb:${AWS_REGION}:${AWS_ACCOUNT_ID}:table/${DYNAMODB_PREFERENCES_TABLE}*\"
      ]
    }]
  }" 2>/dev/null

# Attach S3 policy
aws iam put-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-name "s3-access" \
  --policy-document "{
    \"Version\": \"2012-10-17\",
    \"Statement\": [{
      \"Effect\": \"Allow\",
      \"Action\": [\"s3:*\"],
      \"Resource\": \"arn:aws:s3:::${S3_BUCKET}/*\"
    }]
  }" 2>/dev/null

# Attach Bedrock policy
aws iam put-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-name "bedrock-access" \
  --policy-document '{
    "Version": "2012-10-17",
    "Statement": [{
      "Effect": "Allow",
      "Action": ["bedrock:*"],
      "Resource": "*"
    }]
  }' 2>/dev/null

# Attach basic execution policy
aws iam attach-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" 2>/dev/null || true

log "Waiting for IAM role to propagate (5s)..."
sleep 5

# Package and deploy Lambda
log "Packaging and deploying Lambda function..."
mkdir -p /tmp/email-reply-agent-lambda
cp -r "$BACKEND_DIR"/* /tmp/email-reply-agent-lambda/
cd /tmp/email-reply-agent-lambda

# Create python layer directory and install dependencies
mkdir -p python
pip install -r requirements.txt -t python/ --quiet 2>/dev/null || pip install -r requirements.txt -t python/

# Zip it
zip -r /tmp/lambda-function.zip . -x ".git*" ".env*" "__pycache__/*" "*.pyc" "venv/*" >/dev/null 2>&1

# Deploy Lambda
if aws lambda get-function --function-name "$LAMBDA_FUNCTION_NAME" --region "$AWS_REGION" >/dev/null 2>&1; then
  log "Updating Lambda function..."
  aws lambda update-function-code \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --zip-file fileb:///tmp/lambda-function.zip \
    --region "$AWS_REGION" >/dev/null
else
  log "Creating Lambda function..."
  aws lambda create-function \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --role "$ROLE_ARN" \
    --handler app.handler \
    --runtime python3.12 \
    --zip-file fileb:///tmp/lambda-function.zip \
    --timeout 30 \
    --memory-size 512 \
    --environment "Variables={AWS_REGION=${AWS_REGION},DYNAMODB_THREADS_TABLE=${DYNAMODB_THREADS_TABLE},DYNAMODB_PREFERENCES_TABLE=${DYNAMODB_PREFERENCES_TABLE},S3_BUCKET_NAME=${S3_BUCKET}}" \
    --region "$AWS_REGION" >/dev/null
fi

# Update environment variables
aws lambda update-function-configuration \
  --function-name "$LAMBDA_FUNCTION_NAME" \
  --environment "Variables={AWS_REGION=${AWS_REGION},DYNAMODB_THREADS_TABLE=${DYNAMODB_THREADS_TABLE},DYNAMODB_PREFERENCES_TABLE=${DYNAMODB_PREFERENCES_TABLE},S3_BUCKET_NAME=${S3_BUCKET}}" \
  --region "$AWS_REGION" >/dev/null 2>&1 || true

# Create or get Function URL
log "Setting up Lambda Function URL..."
FUNCTION_URL=$(aws lambda get-function-url-config \
  --function-name "$LAMBDA_FUNCTION_NAME" \
  --region "$AWS_REGION" \
  --query 'FunctionUrl' \
  --output text 2>/dev/null) || \
FUNCTION_URL=$(aws lambda create-function-url-config \
  --function-name "$LAMBDA_FUNCTION_NAME" \
  --auth-type NONE \
  --cors "AllowOrigins=*,AllowMethods=GET;POST;DELETE;OPTIONS,AllowHeaders=*" \
  --region "$AWS_REGION" \
  --query 'FunctionUrl' \
  --output text)

log "Lambda Function URL: $FUNCTION_URL"

# Build frontend
log "Building frontend..."
cd "$FRONTEND_DIR"
npm ci >/dev/null 2>&1 || npm install >/dev/null 2>&1
VITE_API_BASE_URL="$FUNCTION_URL" npm run build >/dev/null 2>&1

# Deploy to Amplify (optional - requires git repo)
if [ -d "$PROJECT_ROOT/.git" ]; then
  log "Pushing to git repository for Amplify deployment..."
  git add -A
  git commit -m "Deploy Email Reply Agent" 2>/dev/null || warn "No changes to commit"
  git push >/dev/null 2>&1 || warn "Git push failed - set up Amplify manually"
else
  warn "No git repository found - set up Amplify manually or initialize git"
fi

# Summary
echo ""
log "=========================================="
log "Deployment Complete!"
log "=========================================="
echo ""
echo "API Endpoint: $FUNCTION_URL"
echo ""
echo "Frontend build: $FRONTEND_DIR/dist"
echo ""
echo "Next steps:"
echo "1. Set up Amplify Hosting (AWS Console or amplify-cli)"
echo "2. Connect the frontend/dist directory"
echo "3. Set environment variable: VITE_API_BASE_URL=$FUNCTION_URL"
echo ""
echo "Frontend .env.local:"
echo "VITE_API_BASE_URL=$FUNCTION_URL"
echo ""
log "=========================================="

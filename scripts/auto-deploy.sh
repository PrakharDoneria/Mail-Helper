#!/bin/bash
#
# Email Reply Agent - Complete Auto-Deploy Script
# Handles: environment setup, AWS resource creation, backend/frontend deployment
# Returns: Frontend URL + Lambda Function URL
#
# Usage: bash scripts/auto-deploy.sh
#

set -e

if [ -d "Mail-Helper" ]; then
  rm -rf Mail-Helper
fi

# Color codes
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

# Utility functions
log() { echo -e "${GREEN}[✓]${NC} $1"; }
info() { echo -e "${BLUE}[i]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; exit 1; }
header() { echo -e "\n${BLUE}========================================${NC}\n$1\n${BLUE}========================================${NC}\n"; }

# Configuration
AWS_REGION="${AWS_REGION:-ap-south-1}"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$PROJECT_ROOT/backend"
FRONTEND_DIR="$PROJECT_ROOT/frontend"
SCRIPTS_DIR="$PROJECT_ROOT/scripts"

# Constants
LAMBDA_FUNCTION_NAME="email-reply-agent-api"
DYNAMODB_THREADS_TABLE="EmailThreads"
DYNAMODB_PREFERENCES_TABLE="UserPreferences"
AMPLIFY_APP_NAME="email-reply-agent"
ENVIRONMENT="${ENVIRONMENT:-production}"

# Global variables
AWS_ACCOUNT_ID=""
S3_BUCKET=""
LAMBDA_ROLE_ARN=""
LAMBDA_FUNCTION_URL=""
FRONTEND_URL=""

# ============================================================================
# Check Prerequisites
# ============================================================================

check_prerequisites() {
  header "Checking Prerequisites"
  
  local missing=0
  
  # Check AWS CLI
  if ! command -v aws &> /dev/null; then
    error "AWS CLI not found. Install from: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
  fi
  log "AWS CLI found"
  
  # Check AWS credentials
  if ! aws sts get-caller-identity &>/dev/null 2>&1; then
    error "AWS credentials not configured. Run: aws configure"
  fi
  log "AWS credentials valid"
  
  # Check other tools
  for tool in zip node npm python3 git; do
    if ! command -v $tool &> /dev/null; then
      warn "$tool not found"
      missing=$((missing + 1))
    else
      log "$tool found"
    fi
  done
  
  if [ $missing -gt 0 ]; then
    error "Missing $missing required tools. Install them and try again."
  fi
  
  # Get AWS Account ID
  if ! AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null); then
    error "Cannot retrieve AWS Account ID. Check your credentials with: aws sts get-caller-identity"
  fi
  log "AWS Account ID: $AWS_ACCOUNT_ID"
  
  # Set bucket name
  S3_BUCKET="email-reply-agent-files-${AWS_ACCOUNT_ID}-${AWS_REGION}"
  
  # Set role name
  LAMBDA_ROLE_NAME="${LAMBDA_FUNCTION_NAME}-role"
}

# ============================================================================
# Setup Environment Variables
# ============================================================================

setup_env_variables() {
  header "Setting Up Environment Variables"
  
  # Backend .env
  if [ -f "$BACKEND_DIR/.env" ]; then
    warn "Backend .env already exists, skipping"
  else
    log "Creating backend/.env"
    cat > "$BACKEND_DIR/.env" << EOF
AWS_REGION=$AWS_REGION
AWS_ACCOUNT_ID=$AWS_ACCOUNT_ID
DYNAMODB_THREADS_TABLE=$DYNAMODB_THREADS_TABLE
DYNAMODB_PREFERENCES_TABLE=$DYNAMODB_PREFERENCES_TABLE
S3_BUCKET_NAME=$S3_BUCKET
DEFAULT_USER_ID=default_father_profile
DEFAULT_MODEL_ID=openai.gpt-6.2-sol
ENVIRONMENT=$ENVIRONMENT
DEBUG=false
EOF
    log "Backend .env created"
  fi
  
  # Frontend .env.local (will be populated after Lambda deployment)
  if [ -f "$FRONTEND_DIR/.env.local" ]; then
    warn "Frontend .env.local already exists, skipping"
  else
    log "Frontend .env.local will be created after Lambda deployment"
  fi
}

# ============================================================================
# Create AWS Resources
# ============================================================================

create_dynamodb_tables() {
  header "Creating DynamoDB Tables"
  
  # EmailThreads table
  if aws dynamodb describe-table --table-name "$DYNAMODB_THREADS_TABLE" --region "$AWS_REGION" &>/dev/null 2>&1; then
    warn "Table $DYNAMODB_THREADS_TABLE already exists"
  else
    log "Creating table $DYNAMODB_THREADS_TABLE..."
    if ! aws dynamodb create-table \
      --table-name "$DYNAMODB_THREADS_TABLE" \
      --attribute-definitions AttributeName=threadId,AttributeType=S \
      --key-schema AttributeName=threadId,KeyType=HASH \
      --billing-mode PAY_PER_REQUEST \
      --region "$AWS_REGION" \
      >/dev/null; then
      error "Failed to create $DYNAMODB_THREADS_TABLE table. See the AWS CLI error above."
    fi
  fi

  log "Waiting for $DYNAMODB_THREADS_TABLE to be active (timeout: 60s)..."
  if ! timeout 60 aws dynamodb wait table-exists --table-name "$DYNAMODB_THREADS_TABLE" --region "$AWS_REGION"; then
    error "Timed out waiting for $DYNAMODB_THREADS_TABLE to become active."
  fi
  log "Table $DYNAMODB_THREADS_TABLE ready"
  local ttl_status
  if ! ttl_status=$(aws dynamodb describe-time-to-live \
    --table-name "$DYNAMODB_THREADS_TABLE" \
    --query 'TimeToLiveDescription.TimeToLiveStatus' \
    --output text \
    --region "$AWS_REGION"); then
    error "Failed to check TTL status for $DYNAMODB_THREADS_TABLE."
  fi

  if [[ "$ttl_status" == "DISABLED" ]]; then
    if ! aws dynamodb update-time-to-live \
      --table-name "$DYNAMODB_THREADS_TABLE" \
      --time-to-live-specification Enabled=true,AttributeName=ttl \
      --region "$AWS_REGION" \
      >/dev/null; then
      error "Failed to enable TTL for $DYNAMODB_THREADS_TABLE."
    fi
    log "TTL enabled for $DYNAMODB_THREADS_TABLE"
  elif [[ "$ttl_status" == "ENABLED" || "$ttl_status" == "ENABLING" ]]; then
    log "TTL already enabled or enabling for $DYNAMODB_THREADS_TABLE"
  else
    error "Unexpected TTL status for $DYNAMODB_THREADS_TABLE: $ttl_status"
  fi
  
  # UserPreferences table
  if aws dynamodb describe-table --table-name "$DYNAMODB_PREFERENCES_TABLE" --region "$AWS_REGION" &>/dev/null 2>&1; then
    warn "Table $DYNAMODB_PREFERENCES_TABLE already exists"
  else
    log "Creating table $DYNAMODB_PREFERENCES_TABLE..."
    if ! aws dynamodb create-table \
      --table-name "$DYNAMODB_PREFERENCES_TABLE" \
      --attribute-definitions \
        AttributeName=userId,AttributeType=S \
        AttributeName=ruleId,AttributeType=S \
      --key-schema \
        AttributeName=userId,KeyType=HASH \
        AttributeName=ruleId,KeyType=RANGE \
      --billing-mode PAY_PER_REQUEST \
      --region "$AWS_REGION" \
      >/dev/null; then
      error "Failed to create $DYNAMODB_PREFERENCES_TABLE table. See the AWS CLI error above."
    fi
    
    log "Waiting for $DYNAMODB_PREFERENCES_TABLE to be active (timeout: 60s)..."
    if ! timeout 60 aws dynamodb wait table-exists --table-name "$DYNAMODB_PREFERENCES_TABLE" --region "$AWS_REGION"; then
      error "Timed out waiting for $DYNAMODB_PREFERENCES_TABLE to become active."
    fi
    log "Table $DYNAMODB_PREFERENCES_TABLE ready"
  fi
}

create_s3_bucket() {
  header "Creating S3 Bucket"
  
  if aws s3api head-bucket --bucket "$S3_BUCKET" --region "$AWS_REGION" 2>/dev/null; then
    warn "Bucket $S3_BUCKET already exists"
  else
    log "Creating bucket $S3_BUCKET..."
    if [ "$AWS_REGION" = "us-east-1" ]; then
      aws s3api create-bucket \
        --bucket "$S3_BUCKET" \
        --region "$AWS_REGION" \
        >/dev/null
    else
      aws s3api create-bucket \
        --bucket "$S3_BUCKET" \
        --region "$AWS_REGION" \
        --create-bucket-configuration LocationConstraint="$AWS_REGION" \
        >/dev/null
    fi
    log "Bucket created"
  fi
  
  # Block public access
  log "Blocking public access..."
  aws s3api put-public-access-block \
    --bucket "$S3_BUCKET" \
    --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
    >/dev/null
  
  # Add lifecycle rule
  log "Adding 7-day lifecycle rule..."
  aws s3api put-bucket-lifecycle-configuration \
    --bucket "$S3_BUCKET" \
    --lifecycle-configuration '{
      "Rules": [{
        "ID": "DeleteOldAttachments",
        "Status": "Enabled",
        "Expiration": {"Days": 7},
        "Filter": {"Prefix": "threads/"}
      }]
    }' \
    >/dev/null
  
  log "S3 bucket ready"
}

create_lambda_role() {
  header "Creating Lambda IAM Role"
  
  if aws iam get-role --role-name "$LAMBDA_ROLE_NAME" >/dev/null 2>&1; then
    warn "Role $LAMBDA_ROLE_NAME already exists"
    LAMBDA_ROLE_ARN=$(aws iam get-role --role-name "$LAMBDA_ROLE_NAME" --query 'Role.Arn' --output text)
  else
    log "Creating role $LAMBDA_ROLE_NAME..."
    LAMBDA_ROLE_ARN=$(aws iam create-role \
      --role-name "$LAMBDA_ROLE_NAME" \
      --assume-role-policy-document '{
        "Version": "2012-10-17",
        "Statement": [{
          "Effect": "Allow",
          "Principal": {"Service": "lambda.amazonaws.com"},
          "Action": "sts:AssumeRole"
        }]
      }' \
      --query 'Role.Arn' \
      --output text)
    log "Role created: $LAMBDA_ROLE_ARN"
  fi
  
  # Attach DynamoDB policy
  log "Attaching DynamoDB policy..."
  aws iam put-role-policy \
    --role-name "$LAMBDA_ROLE_NAME" \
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
    }" \
    >/dev/null
  
  # Attach S3 policy
  log "Attaching S3 policy..."
  aws iam put-role-policy \
    --role-name "$LAMBDA_ROLE_NAME" \
    --policy-name "s3-access" \
    --policy-document "{
      \"Version\": \"2012-10-17\",
      \"Statement\": [{
        \"Effect\": \"Allow\",
        \"Action\": [\"s3:*\"],
        \"Resource\": \"arn:aws:s3:::${S3_BUCKET}/*\"
      }]
    }" \
    >/dev/null
  
  # Attach Bedrock policy
  log "Attaching Bedrock policy..."
  aws iam put-role-policy \
    --role-name "$LAMBDA_ROLE_NAME" \
    --policy-name "bedrock-access" \
    --policy-document '{
      "Version": "2012-10-17",
      "Statement": [{
        "Effect": "Allow",
        "Action": ["bedrock:*"],
        "Resource": "*"
      }]
    }' \
    >/dev/null
  
  # Attach CloudWatch Logs policy
  log "Attaching CloudWatch Logs policy..."
  aws iam attach-role-policy \
    --role-name "$LAMBDA_ROLE_NAME" \
    --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" \
    >/dev/null
  
  log "IAM role ready"
  log "Waiting 5s for IAM propagation..."
  sleep 5
}

# ============================================================================
# Deploy Lambda Function
# ============================================================================

deploy_lambda() {
  header "Deploying Lambda Function"
  
  local zip_file="/tmp/lambda-function-$(date +%s).zip"
  local temp_dir="/tmp/email-reply-agent-lambda-$$"
  
  # Create temp directory
  mkdir -p "$temp_dir"
  cp -r "$BACKEND_DIR"/* "$temp_dir/"
  
  cd "$temp_dir"
  
  # Install dependencies
  log "Installing Python dependencies..."
  pip install -r requirements.txt -t . \
    --platform manylinux2014_x86_64 \
    --implementation cp \
    --python-version 3.12 \
    --only-binary=:all: \
    --upgrade --quiet 2>/dev/null || \
  pip install -r requirements.txt -t . \
    --platform manylinux2014_x86_64 \
    --implementation cp \
    --python-version 3.12 \
    --only-binary=:all: \
    --upgrade
  
  # Create zip
  log "Creating deployment package..."
  zip -r "$zip_file" . \
    -x ".git*" ".env*" "__pycache__/*" "*.pyc" "venv/*" "*.egg-info/*" \
    >/dev/null
  
  cd - >/dev/null
  
  # Upload deployment package to S3 (bypasses 70MB direct upload limit)
  local s3_key="lambda/deployment.zip"
  log "Uploading deployment package to S3..."
  aws s3 cp "$zip_file" "s3://$S3_BUCKET/$s3_key" --region "$AWS_REGION" >/dev/null
  
  # Check if function exists
  if aws lambda get-function --function-name "$LAMBDA_FUNCTION_NAME" --region "$AWS_REGION" >/dev/null 2>&1; then
    log "Updating existing Lambda function..."
    aws lambda update-function-code \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --s3-bucket "$S3_BUCKET" \
      --s3-key "$s3_key" \
      --region "$AWS_REGION" \
      >/dev/null
    
    # Wait for update to complete
    aws lambda wait function-updated-v2 \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --region "$AWS_REGION"
  else
    log "Creating new Lambda function..."
    aws lambda create-function \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --role "$LAMBDA_ROLE_ARN" \
      --handler app.handler \
      --runtime python3.12 \
      --code "S3Bucket=$S3_BUCKET,S3Key=$s3_key" \
      --timeout 30 \
      --memory-size 512 \
      --region "$AWS_REGION" \
      >/dev/null

    # Wait for function to become active before updating configuration
    aws lambda wait function-active-v2 \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --region "$AWS_REGION"
  fi
  
  # Update environment variables
  log "Setting environment variables..."
  aws lambda update-function-configuration \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --environment "Variables={
      DYNAMODB_THREADS_TABLE=$DYNAMODB_THREADS_TABLE,
      DYNAMODB_PREFERENCES_TABLE=$DYNAMODB_PREFERENCES_TABLE,
      S3_BUCKET_NAME=$S3_BUCKET
    }" \
    --region "$AWS_REGION" \
    >/dev/null
  
  # Create or get Function URL
  log "Setting up Lambda Function URL..."
  if aws lambda get-function-url-config --function-name "$LAMBDA_FUNCTION_NAME" --region "$AWS_REGION" >/dev/null 2>&1; then
    log "Updating existing Function URL config..."
    LAMBDA_FUNCTION_URL=$(aws lambda update-function-url-config \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --auth-type NONE \
      --cors '{"AllowOrigins":["*"],"AllowMethods":["*"],"AllowHeaders":["*"]}' \
      --region "$AWS_REGION" \
      --query 'FunctionUrl' \
      --output text)
  else
    LAMBDA_FUNCTION_URL=$(aws lambda create-function-url-config \
      --function-name "$LAMBDA_FUNCTION_NAME" \
      --auth-type NONE \
      --cors '{"AllowOrigins":["*"],"AllowMethods":["*"],"AllowHeaders":["*"]}' \
      --region "$AWS_REGION" \
      --query 'FunctionUrl' \
      --output text)
  fi
  
  # Ensure public invoke permissions for Function URL (InvokeFunctionUrl + InvokeFunction)
  aws lambda add-permission \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --statement-id FunctionURLAllowPublicAccess \
    --action lambda:InvokeFunctionUrl \
    --principal "*" \
    --function-url-auth-type NONE \
    --region "$AWS_REGION" >/dev/null 2>&1 || true

  aws lambda add-permission \
    --function-name "$LAMBDA_FUNCTION_NAME" \
    --statement-id FunctionURLAllowInvokeFunction \
    --action lambda:InvokeFunction \
    --principal "*" \
    --region "$AWS_REGION" >/dev/null 2>&1 || true

  LAMBDA_FUNCTION_URL="${LAMBDA_FUNCTION_URL%/}"
  log "Lambda Function URL: $LAMBDA_FUNCTION_URL"
  
  # Cleanup
  rm -rf "$temp_dir" "$zip_file"
}

# ============================================================================
# Build & Deploy Frontend
# ============================================================================

build_frontend() {
  header "Building Frontend"
  
  cd "$FRONTEND_DIR"
  
  log "Installing npm dependencies..."
  npm ci >/dev/null 2>&1 || npm install >/dev/null 2>&1
  
  log "Creating .env.local..."
  cat > .env.local << EOF
VITE_API_BASE_URL=$LAMBDA_FUNCTION_URL
EOF
  
  log "Building with Vite..."
  VITE_API_BASE_URL="$LAMBDA_FUNCTION_URL" npm run build >/dev/null
  
  log "Frontend built to: $FRONTEND_DIR/dist"
  
  cd - >/dev/null
}

deploy_amplify() {
  header "Deploying to Amplify"

  local dist_dir="$FRONTEND_DIR/dist"
  if [ ! -d "$dist_dir" ]; then
    warn "Frontend build directory not found: $dist_dir"
    return 1
  fi

  # Find or create Amplify app
  local app_id
  app_id=$(aws amplify list-apps --region "$AWS_REGION" \
    --query "apps[?name=='$AMPLIFY_APP_NAME'].appId | [0]" --output text 2>/dev/null)

  if [ -z "$app_id" ] || [ "$app_id" = "None" ]; then
    log "Creating Amplify app '$AMPLIFY_APP_NAME'..."
    app_id=$(aws amplify create-app --name "$AMPLIFY_APP_NAME" --region "$AWS_REGION" \
      --query 'app.appId' --output text)
  else
    log "Using existing Amplify app: $app_id"
  fi

  # Find or create 'main' branch
  if ! aws amplify get-branch --app-id "$app_id" --branch-name "main" --region "$AWS_REGION" >/dev/null 2>&1; then
    log "Creating 'main' branch..."
    aws amplify create-branch --app-id "$app_id" --branch-name "main" --region "$AWS_REGION" >/dev/null
  fi

  # Zip dist/ and deploy via Amplify manual deployment
  local dist_zip="/tmp/frontend-dist.zip"
  rm -f "$dist_zip"
  (cd "$dist_dir" && zip -r "$dist_zip" . >/dev/null)

  log "Uploading frontend build to Amplify..."
  local deploy_info
  deploy_info=$(aws amplify create-deployment --app-id "$app_id" --branch-name "main" --region "$AWS_REGION" \
    --query '[jobId, zipUploadUrl]' --output text)
  local job_id
  local upload_url
  job_id=$(echo "$deploy_info" | awk '{print $1}')
  upload_url=$(echo "$deploy_info" | awk '{print $2}')

  curl -s -X PUT -T "$dist_zip" "$upload_url" >/dev/null
  aws amplify start-deployment --app-id "$app_id" --branch-name "main" --job-id "$job_id" --region "$AWS_REGION" >/dev/null
  rm -f "$dist_zip"

  AMPLIFY_URL="https://main.${app_id}.amplifyapp.com"
  log "📱 Frontend Live URL: $AMPLIFY_URL"
}

# ============================================================================
# Output Results
# ============================================================================

output_results() {
  header "✅ Deployment Complete"
  
  cat << EOF
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 DEPLOYMENT SUMMARY
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🔵 AWS RESOURCES
  Region:              $AWS_REGION
  Account ID:          $AWS_ACCOUNT_ID
  
📦 DYNAMODB TABLES
  EmailThreads:        ✓ Ready
  UserPreferences:     ✓ Ready
  
🪣 S3 BUCKET
  Name:                $S3_BUCKET
  Lifecycle:           7-day auto-delete
  Public Access:       Blocked
  
⚡ LAMBDA FUNCTION
  Name:                $LAMBDA_FUNCTION_NAME
  Runtime:             Python 3.12
  Memory:              512 MB
  Timeout:             30 seconds
  
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🔗 ENDPOINTS
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📡 Lambda Function URL (Backend API):
   $LAMBDA_FUNCTION_URL

📱 Frontend Live URL:
   ${AMPLIFY_URL:-Not deployed}

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 NEXT STEPS
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

🚀 Option 1: Deploy Frontend to Amplify (Recommended)
   
   npm install -g @aws-amplify/cli
   cd $PROJECT_ROOT
   amplify init
   amplify add hosting
   amplify publish

   Then set environment variable:
   VITE_API_BASE_URL=$LAMBDA_FUNCTION_URL

🚀 Option 2: Deploy Frontend to S3 + CloudFront
   
   aws s3 sync $FRONTEND_DIR/dist s3://your-bucket-name/
   # Set up CloudFront distribution for S3 bucket

🚀 Option 3: Local Testing
   
   VITE_API_BASE_URL=$LAMBDA_FUNCTION_URL npm run dev

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ VERIFICATION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Test your Lambda API:
  curl $LAMBDA_FUNCTION_URL/health

View Lambda logs:
  aws logs tail /aws/lambda/$LAMBDA_FUNCTION_NAME --follow

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Environment file saved to: $BACKEND_DIR/.env
Frontend config saved to: $FRONTEND_DIR/.env.local

🎉 Ready to use! Start composing AI-powered emails.

EOF

  # Save URLs to file for easy access
  cat > "$PROJECT_ROOT/DEPLOYMENT_URLS.txt" << EOF
# Email Reply Agent - Deployment URLs
# Generated: $(date)

LAMBDA_FUNCTION_URL=$LAMBDA_FUNCTION_URL
FRONTEND_BUILD_DIR=$FRONTEND_DIR/dist
AWS_REGION=$AWS_REGION
AWS_ACCOUNT_ID=$AWS_ACCOUNT_ID

# Environment Variables
VITE_API_BASE_URL=$LAMBDA_FUNCTION_URL
EOF

  log "URLs saved to: $PROJECT_ROOT/DEPLOYMENT_URLS.txt"
}

# ============================================================================
# Error Handler
# ============================================================================

cleanup() {
  local exit_code=$?
  if [ $exit_code -ne 0 ]; then
    echo ""
    error "Deployment failed with exit code $exit_code"
    echo ""
    echo "Troubleshooting steps:"
    echo "1. Check AWS credentials: aws sts get-caller-identity"
    echo "2. Check AWS permissions: aws iam get-user"
    echo "3. Check DynamoDB access: aws dynamodb list-tables --region ap-south-1"
    echo "4. View full error output by running: bash scripts/auto-deploy.sh 2>&1 | tee deployment.log"
    echo ""
    echo "For more help, see AUTO_DEPLOY_GUIDE.md"
  fi
}

trap cleanup EXIT

# ============================================================================
# Main Execution
# ============================================================================

main() {
  clear
  
  cat << "EOF"
 ▄▀▀▀▀▀▀▀▄  █▀▀█   █▀▀█  ▄▀▀▀▀▀▀▀▀█       ▄▀▀▀▀▀▀▀▄  █▀▀█      █▀▀▀▄ ▄▀▀▀█  ▄▀▀▀▀▀▀▀▄  █▀▀█ █▀▀█         ▄▀▀▀▀▀▀▀▀█ █▀▀▀▀▀▀▀▀▄ 
█   ▄▄▄   █ █  █   █  █ █   ▄▄▄▄▄▄█      █   ▄▄▄   █ █  █      █    ▀    █ █   ▄▄▄   █ █  █ █  █        █  █▄▄▄▄▄▄█ █  ▄▄▄▄   █
█  █   █  █ █  █   █  █ █  ▀▄▄▄▄         █  █   █  █ █  █      █  █▄ ▄█  █ █  █   █  █ █  █ █  █        █  █▄▄▄▄▄   █  █▄▄▄▀  █
▀  ▀▄▄▄█  ▄ ▀  ▀ ▄ █  ▄  ▀▄     ▀▄       ▀  ▀▄▄▄█  ▄ ▀  ▄      ▀  █ ▀ █  ▄ ▀  ▀▄▄▄█  ▄ ▀  ▄ ▀  ▀        ▀       █   ▀        ▄ 
█         █ █  █▀ ▀█  █    ▀▀▀▀▄  █      █         █ █  █      █  █   █  █ █         █ █  █ █  █        █  █▀▀▀▀▀   █  █▀▀▀▄  █
█  █▀▀▀█  █ █    ▄    █ █▀▀▀▀▀▀   █      █  █▀▀▀█  █ █  █      █  █   █  █ █  █▀▀▀█  █ █  █ █  █▀▀▀▀▀▀█ █  █▀▀▀▀▀▀█ █  █   █  █
█▄▄█   █▄▄█ █▄▄▄▀ ▀▄▄▄█ █▄▄▄▄▄▄▄▄▀       █▄▄█   █▄▄█ █▄▄█      █▄▄█   █▄▄█ █▄▄█   █▄▄█ █▄▄█  ▀▄▄▄▄▄▄▄▄█  ▀▄▄▄▄▄▄▄▄█ █▄▄█   █▄▄█                                                                
 
        Email Reply & Revision Agent - Auto Deploy
        
EOF

  log "Starting deployment process..."
  
  check_prerequisites
  setup_env_variables
  create_dynamodb_tables
  create_s3_bucket
  create_lambda_role
  deploy_lambda
  build_frontend
  deploy_amplify
  output_results
  
  log "Deployment completed successfully!"
}

# Run main function
main

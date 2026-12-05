# Auto-Deploy Guide

## 🚀 One-Command Deployment

Deploy the entire Email Reply Agent to AWS in one command:

```bash
bash scripts/auto-deploy.sh
```

That's it! The script handles everything.

---

## 📋 What the Auto-Deploy Script Does

✅ **Checks Prerequisites**
- Verifies AWS CLI installed
- Verifies credentials configured
- Checks Node.js, Python, Git
- Gets your AWS Account ID

✅ **Creates Environment Files**
- `backend/.env` with AWS config
- `frontend/.env.local` with API endpoint

✅ **Creates AWS Resources** (if they don't exist)
- DynamoDB: EmailThreads table
- DynamoDB: UserPreferences table
- S3: Attachment storage bucket
- IAM Role: Lambda execution role
- Bedrock, DynamoDB, S3 permissions

✅ **Deploys Lambda Function**
- Packages Python backend
- Installs dependencies
- Creates/updates Lambda function
- Configures Function URL with CORS
- Sets environment variables

✅ **Builds Frontend**
- Installs npm dependencies
- Configures API endpoint
- Builds React app with Vite
- Outputs to `frontend/dist`

✅ **Returns URLs**
- Lambda Function URL (Backend API)
- Frontend build location
- Deployment configuration file

---

## 🎯 Complete Deployment Flow

### Step 1: Clone Repository
```bash
git clone https://github.com/PrakharDoneria/Mail-Helper
cd Mail-Helper
```

### Step 2: Configure AWS (if not already done)
```bash
aws configure
# Enter: AWS Access Key ID
# Enter: AWS Secret Access Key
# Enter: Default region (suggested: ap-south-1)
# Enter: Default output format (json)
```

### Step 3: Run Auto-Deploy
```bash
bash scripts/auto-deploy.sh
```

The script will:
1. Verify all prerequisites
2. Create environment files
3. Create AWS resources
4. Deploy Lambda
5. Build frontend
6. Output deployment URLs

### Step 4: Get Your URLs

After deployment completes, you'll see:

```
📡 Lambda Function URL (Backend API):
   https://xxxxxxxxxxxxx.lambda-url.ap-south-1.on.aws

📱 Frontend:
   Local Build:       /path/to/Mail Helper/frontend/dist
```

**Save these URLs!**

---

## 📱 Deploy Frontend to Amplify

After auto-deploy completes:

### Option 1: Amplify CLI (Recommended)

```bash
# Install Amplify CLI globally
npm install -g @aws-amplify/cli

# Initialize Amplify
cd Mail-Helper
amplify init
# Select: AWS region = ap-south-1
# Select: profile = default
# Answer remaining prompts with defaults

# Add hosting
amplify add hosting
# Select: Amplify Hosting (managed Git-based deployments)

# Configure environment variable
# In Amplify Console:
# - App settings > Environment variables
# - Add: VITE_API_BASE_URL=<your-lambda-url>
# - Redeploy

# Deploy
amplify publish
```

### Option 2: AWS Amplify Console (Manual)

1. Go to [AWS Amplify Console](https://console.aws.amazon.com/amplify/)
2. Click "Create app" > "Host web app"
3. Connect your GitHub/GitLab repository
4. Build settings: Keep default
5. Deploy
6. Add environment variable: `VITE_API_BASE_URL=<your-lambda-url>`
7. Redeploy

### Option 3: S3 + CloudFront

```bash
# Upload frontend to S3
aws s3 sync frontend/dist s3://my-bucket-name/

# Create CloudFront distribution for the S3 bucket
# (Do this in AWS Console)
```

---

## 🔧 Manual Configuration

If you need to modify configuration after deployment:

### Update Lambda Environment Variables
```bash
aws lambda update-function-configuration \
  --function-name email-reply-agent-api \
  --environment Variables={AWS_REGION=ap-south-1,DYNAMODB_THREADS_TABLE=EmailThreads} \
  --region ap-south-1
```

### Update Frontend API Endpoint
Edit `frontend/.env.local`:
```
VITE_API_BASE_URL=https://new-lambda-url.lambda-url.ap-south-1.on.aws
```

Then rebuild:
```bash
cd frontend
npm run build
```

---

## 📊 Redeployment (Updates)

To redeploy after making code changes:

### Just Backend Changes
```bash
bash scripts/auto-deploy.sh
# Script detects existing resources and updates Lambda only
```

### Just Frontend Changes
```bash
cd frontend
VITE_API_BASE_URL=<your-lambda-url> npm run build
# Then deploy to Amplify or S3
```

### Both Changes
```bash
bash scripts/auto-deploy.sh
# Then redeploy frontend to Amplify
```

---

## ✅ Verification

### Test Lambda API
```bash
# Get health status
curl https://xxxxxxxxxxxxx.lambda-url.ap-south-1.on.aws/health

# Expected response:
# {"status":"healthy","region":"ap-south-1","environment":"production"}

# List available models
curl https://xxxxxxxxxxxxx.lambda-url.ap-south-1.on.aws/models | jq
```

### View Lambda Logs
```bash
aws logs tail /aws/lambda/email-reply-agent-api --follow
```

### Check DynamoDB Tables
```bash
aws dynamodb list-tables --region ap-south-1
```

### Check S3 Bucket
```bash
aws s3 ls s3://email-reply-agent-files-<account-id>-ap-south-1
```

---

## 🐛 Troubleshooting

### "AWS CLI not found"
```bash
# Install AWS CLI: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
```

### "AWS credentials not configured"
```bash
aws configure
# Enter your AWS credentials
```

### "Permission denied"
```bash
# Check IAM role has these policies:
# - AWSLambdaBasicExecutionRole
# - Custom policies for DynamoDB, S3, Bedrock

# See backend/.env for required tables and bucket
```

### "Lambda timeout"
Lambda is set to 30 seconds timeout. If you get timeouts:
```bash
aws lambda update-function-configuration \
  --function-name email-reply-agent-api \
  --timeout 60 \
  --region ap-south-1
```

### "Frontend build fails"
```bash
# Clear cache and reinstall
cd frontend
rm -rf node_modules
npm ci
VITE_API_BASE_URL=<your-lambda-url> npm run build
```

### "CORS errors"
Lambda Function URL is configured with open CORS. If you still get errors:
```bash
# Update CORS configuration
aws lambda update-function-url-config \
  --function-name email-reply-agent-api \
  --cors AllowOrigins='*',AllowMethods='GET;POST;DELETE;OPTIONS',AllowHeaders='*' \
  --region ap-south-1
```

---

## 📁 Configuration Files

After deployment, these files are created/modified:

| File | Purpose |
|------|---------|
| `backend/.env` | AWS resource names and credentials |
| `frontend/.env.local` | Lambda API endpoint |
| `DEPLOYMENT_URLS.txt` | Reference for deployment endpoints |

**Keep these files safe!** They contain your AWS configuration.

---

## 🔄 Idempotent Design

The auto-deploy script is **idempotent** — you can run it multiple times safely:

✅ If resources exist, they won't be recreated  
✅ If Lambda exists, it will be updated  
✅ If DynamoDB tables exist, they'll be reused  
✅ If S3 bucket exists, it will be reused  
✅ Configuration files won't be overwritten  

---

## 📊 Cost

**Monthly estimate (100 emails/month):**
- Bedrock: $0.50
- Lambda: $0.05
- DynamoDB: $1.00
- S3: $0.10
- Amplify: $0.00 (free tier)
- **Total: ~$1.65**

---

## 🎓 Manual Deployment Alternative

If you prefer to deploy manually or have special requirements:

```bash
# 1. Create DynamoDB tables
aws dynamodb create-table ...

# 2. Create S3 bucket
aws s3api create-bucket ...

# 3. Create IAM role
aws iam create-role ...

# 4. Package and deploy Lambda
cd backend
zip -r lambda.zip .
aws lambda create-function ...

# 5. Build and deploy frontend
cd ../frontend
npm run build
aws s3 sync dist/ s3://bucket/
```

See `README.md` for detailed manual deployment steps.

---

## 🎉 You're Done!

After running `bash scripts/auto-deploy.sh`:

1. **Backend is live** at the Lambda Function URL
2. **Frontend is built** in `frontend/dist`
3. **Resources are created** in your AWS account
4. **Environment files are configured** automatically

Next:
- Deploy frontend to Amplify
- Test the application
- Share your URLs!

---

## 📞 Support

- **Logs:** Check `aws logs tail /aws/lambda/email-reply-agent-api --follow`
- **Status:** Test with `curl <lambda-url>/health`
- **Configuration:** See `backend/.env` and `frontend/.env.local`
- **Full docs:** See `README.md`

Happy deploying! 🚀

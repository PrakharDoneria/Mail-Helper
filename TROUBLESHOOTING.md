# Troubleshooting Guide

## DynamoDB Creation Failed (Exit Code 252)

If you see this error:
```
[✗] Deployment failed with exit code 252
```

### Root Causes & Solutions

#### 1. **AWS Credentials Not Configured**

**Symptoms:**
- Error happens immediately when creating DynamoDB tables
- `aws sts get-caller-identity` returns "not found" or "access denied"

**Solution:**
```bash
# Configure AWS credentials
aws configure

# When prompted, enter:
# AWS Access Key ID: (your access key)
# AWS Secret Access Key: (your secret key)
# Default region: ap-south-1
# Default output format: json

# Verify it worked
aws sts get-caller-identity
# Should return: {Account: "056285329963", UserId: "...", Arn: "..."}
```

---

#### 2. **IAM User Lacks DynamoDB Permissions**

**Symptoms:**
- `aws sts get-caller-identity` works
- DynamoDB table creation fails

**Solution:**

Attach DynamoDB permissions to your IAM user:

```bash
# In AWS Console, go to: IAM > Users > Your User > Add Permissions

# Add this policy inline:
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "dynamodb:*",
      "Resource": "*"
    }
  ]
}

# Or use managed policy: AmazonDynamoDBFullAccess
```

**Verify permissions:**
```bash
aws dynamodb list-tables --region ap-south-1
# Should return: { "TableNames": [] } or existing tables
```

`list-tables` only verifies that listing tables is allowed; it does not verify
permission to create them. The auto-deploy script now prints the AWS CLI error
when table creation fails. Check that the active IAM identity has
`dynamodb:CreateTable` permission for the `EmailThreads` and `UserPreferences`
tables. The deployment also uses `dynamodb:DescribeTable` to detect existing
tables and wait for new tables to become available.

---

#### 3. **Wrong AWS Region**

**Symptoms:**
- Error mentions region issues
- DynamoDB table creation fails

**Solution:**
```bash
# Verify your region is ap-south-1
aws configure get region
# Should show: ap-south-1

# If wrong, reconfigure
aws configure set region ap-south-1

# Then run auto-deploy again
bash scripts/auto-deploy.sh
```

---

#### 4. **AWS Service Unavailable in Region**

**Symptoms:**
- DynamoDB creation fails with "service not available"
- Error mentions region ap-south-1

**Solution:**

Check if DynamoDB is available in ap-south-1:

```bash
# Try to list tables
aws dynamodb list-tables --region ap-south-1

# If it fails, try a different region
AWS_REGION=us-east-1 bash scripts/auto-deploy.sh
```

Supported regions: `us-east-1`, `us-west-2`, `eu-west-1`, `ap-south-1`, etc.

---

#### 5. **AWS CLI Not Properly Installed**

**Symptoms:**
- `aws` command not found in bash/shell
- Prerequisites check fails

**Solution:**

```bash
# Check if AWS CLI is installed
aws --version
# Should show: aws-cli/2.x.x

# If not installed, install it
# On macOS:
curl "https://awscli.amazonaws.com/awscli-exe-macos.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# On Linux:
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# On Windows:
# Download MSI installer from https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
```

---

## Step-by-Step Troubleshooting

### Check 1: AWS Credentials
```bash
aws sts get-caller-identity
```

**Expected output:**
```json
{
    "UserId": "AIDACKCEVSQ6C2EXAMPLE",
    "Account": "056285329963",
    "Arn": "arn:aws:iam::056285329963:user/your-username"
}
```

**If fails:** Run `aws configure` and enter your credentials

---

### Check 2: AWS Permissions
```bash
aws dynamodb list-tables --region ap-south-1
```

**Expected output:**
```json
{
    "TableNames": []
}
```

**If fails:** Add DynamoDB permissions to your IAM user

---

### Check 3: Region Setting
```bash
aws configure get region
```

**Expected output:**
```
ap-south-1
```

**If different:** Run `aws configure set region ap-south-1`

---

### Check 4: Run Auto-Deploy Again
```bash
bash scripts/auto-deploy.sh
```

If it still fails, see **Detailed Debugging** section below.

---

## Detailed Debugging

### Get Full Error Output

```bash
# Run with verbose output
bash scripts/auto-deploy.sh 2>&1 | tee deployment.log

# This saves all output to deployment.log
cat deployment.log
```

### Test Individual Components

**Test DynamoDB:**
```bash
# Try to create a test table
aws dynamodb create-table \
  --table-name test-table \
  --attribute-definitions AttributeName=id,AttributeType=S \
  --key-schema AttributeName=id,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1

# If this works, the issue is with the auto-deploy script
# If it fails, the issue is with AWS setup
```

**Test S3:**
```bash
aws s3api head-bucket \
  --bucket email-reply-agent-files-056285329963-ap-south-1 \
  --region ap-south-1
```

**Test IAM:**
```bash
aws iam get-user
```

**Test Lambda:**
```bash
aws lambda list-functions --region ap-south-1
```

---

## Common Error Messages

### "AccessDenied" or "UnauthorizedOperation"

**Cause:** IAM user lacks permissions  
**Solution:** Add appropriate policies to your IAM user

```bash
# Add this policy to your user:
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:*",
        "s3:*",
        "lambda:*",
        "iam:*",
        "bedrock:*",
        "logs:*"
      ],
      "Resource": "*"
    }
  ]
}
```

### "ValidationException"

**Cause:** Invalid AWS region or service not available  
**Solution:** 
```bash
# Check region
aws configure get region

# Try different region if needed
AWS_REGION=us-east-1 bash scripts/auto-deploy.sh
```

### "ResourceNotFoundException"

**Cause:** Trying to access resource that doesn't exist (usually okay)  
**Solution:** This is normal during first deployment - script will create it

### "ThrottlingException"

**Cause:** Too many API requests  
**Solution:** Wait 30 seconds and retry

```bash
sleep 30
bash scripts/auto-deploy.sh
```

---

## Solution Checklist

Before running auto-deploy again, verify:

- [ ] AWS CLI installed: `aws --version` returns version
- [ ] Credentials configured: `aws sts get-caller-identity` shows your account
- [ ] Region correct: `aws configure get region` returns `ap-south-1`
- [ ] DynamoDB permission: `aws dynamodb list-tables --region ap-south-1` works
- [ ] Other permissions: `aws s3 ls` and `aws lambda list-functions --region ap-south-1` work

---

## Still Having Issues?

### Get Detailed Information

```bash
# Save error log
bash scripts/auto-deploy.sh 2>&1 | tee deployment.log

# Check log
cat deployment.log | tail -50
```

### Check AWS Console

1. Go to [AWS Console](https://console.aws.amazon.com/)
2. Check DynamoDB section - are any tables created?
3. Check Lambda section - is function created?
4. Check CloudWatch Logs - any error messages?
5. Check IAM Policies - what policies does your user have?

### Manual Workaround

If auto-deploy is blocked, manually create resources:

```bash
# 1. Create DynamoDB tables
aws dynamodb create-table \
  --table-name EmailThreads \
  --attribute-definitions AttributeName=threadId,AttributeType=S \
  --key-schema AttributeName=threadId,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --ttl-specification Enabled=true,AttributeName=ttl \
  --region ap-south-1

# 2. Create S3 bucket
aws s3api create-bucket \
  --bucket email-reply-agent-files-056285329963-ap-south-1 \
  --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1

# 3. Then deploy Lambda manually
cd backend
zip -r lambda.zip .
aws lambda create-function \
  --function-name email-reply-agent-api \
  --role arn:aws:iam::056285329963:role/lambda-role \
  --runtime python3.12 \
  --handler app.handler \
  --zip-file fileb://lambda.zip \
  --region ap-south-1
```

---

## Getting Help

### Documentation
- **[AUTO_DEPLOY_GUIDE.md](AUTO_DEPLOY_GUIDE.md)** — Full deployment guide
- **[DEPLOY_CHEATSHEET.md](DEPLOY_CHEATSHEET.md)** — Quick reference
- **[README.md](README.md)** — Project overview

### AWS Resources
- [AWS Bedrock Documentation](https://docs.aws.amazon.com/bedrock/)
- [AWS DynamoDB Documentation](https://docs.aws.amazon.com/dynamodb/)
- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)
- [AWS CLI Documentation](https://docs.aws.amazon.com/cli/)

### Common Issues by Service

| Service | Common Issues | Solution |
|---------|---------------|----------|
| **DynamoDB** | AccessDenied, ResourceNotFound | Add IAM policy, correct region |
| **S3** | AccessDenied, BucketAlreadyExists | Add IAM policy, check bucket name |
| **Lambda** | InvalidRoleARN, AccessDenied | Create IAM role, add permissions |
| **Bedrock** | ModelNotFound, RegionNotAvailable | Check region, enable model access |
| **IAM** | NoSuchEntity, AccessDenied | Verify user exists, has permissions |

---

## Prevention

To avoid these issues in the future:

1. **Use AWS IAM user with these policies:**
   - AmazonDynamoDBFullAccess
   - AmazonS3FullAccess
   - AWSLambdaFullAccess
   - IAMFullAccess
   - AmazonBedrockFullAccess

2. **Always verify region is ap-south-1:**
   ```bash
   aws configure set region ap-south-1
   ```

3. **Test AWS access before running auto-deploy:**
   ```bash
   aws sts get-caller-identity
   aws dynamodb list-tables --region ap-south-1
   ```

4. **Keep AWS CLI updated:**
   ```bash
   pip install --upgrade awscli
   ```

---

## Success Indicators

After fixing the issue, you should see:

```
[✓] AWS CLI found
[✓] AWS credentials valid
[✓] AWS Account ID: 056285329963
[✓] Creating table EmailThreads...
[✓] Table EmailThreads ready
[✓] Creating table UserPreferences...
[✓] Table UserPreferences ready
[✓] S3 bucket ready
[✓] Lambda role ready
[✓] Lambda Function URL: https://xxxxx.lambda-url.ap-south-1.on.aws
[✓] Frontend built to: /path/to/frontend/dist
✅ Deployment Complete
```

---

**Need more help? Check the full AUTO_DEPLOY_GUIDE.md or reach out to AWS Support.**

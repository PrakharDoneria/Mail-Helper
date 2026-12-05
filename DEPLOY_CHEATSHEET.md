# Deploy Cheatsheet

## 🚀 TL;DR - Deploy in 2 Commands

```bash
# 1. Auto-deploy backend + build frontend
bash scripts/auto-deploy.sh

# 2. Deploy frontend to Amplify
amplify init && amplify add hosting && amplify publish
```

Done! Your app is live.

---

## 📋 Quick Reference

### Pre-Deployment
```bash
# Configure AWS (do this once)
aws configure

# Verify AWS access
aws sts get-caller-identity
```

### Auto-Deploy
```bash
# Full deployment (DynamoDB, S3, Lambda, Frontend build)
bash scripts/auto-deploy.sh

# Output: Lambda URL + Frontend build location
```

### After Auto-Deploy

**Option A: Deploy Frontend to Amplify** (Recommended)
```bash
npm install -g @aws-amplify/cli
amplify init
amplify add hosting
# Set env var: VITE_API_BASE_URL=<lambda-url>
amplify publish
```

**Option B: Deploy Frontend to S3**
```bash
aws s3 sync frontend/dist s3://my-bucket/
# Set up CloudFront for S3 bucket
```

**Option C: Local Testing**
```bash
cd frontend
npm run dev
```

### Verify Deployment
```bash
# Test Lambda
curl https://<lambda-url>/health

# View logs
aws logs tail /aws/lambda/email-reply-agent-api --follow

# Check resources
aws dynamodb list-tables --region ap-south-1
aws s3 ls
```

---

## 🔄 Redeploy After Changes

### Backend changes only
```bash
bash scripts/auto-deploy.sh
```

### Frontend changes only
```bash
cd frontend
npm run build
# Deploy to Amplify or S3
```

### Both changes
```bash
bash scripts/auto-deploy.sh
# Then redeploy frontend
```

---

## 🔗 Key URLs

After deployment, you get:

```
Lambda API URL:
  https://xxxxx.lambda-url.ap-south-1.on.aws

Frontend:
  Amplify URL (from deployment)
  or S3/CloudFront URL
  or localhost:5173 (local dev)
```

---

## ⚙️ Configuration

### Auto-Created Files

| File | Contains |
|------|----------|
| `backend/.env` | AWS region, table names, bucket |
| `frontend/.env.local` | Lambda URL |
| `DEPLOYMENT_URLS.txt` | Saved URLs for reference |

### Environment Variables (if manual)

```bash
# Backend
export AWS_REGION=ap-south-1
export DYNAMODB_THREADS_TABLE=EmailThreads
export DYNAMODB_PREFERENCES_TABLE=UserPreferences
export S3_BUCKET_NAME=email-reply-agent-files-<account>-ap-south-1

# Frontend
export VITE_API_BASE_URL=https://<lambda-url>/
```

---

## 🐛 Quick Fixes

| Problem | Solution |
|---------|----------|
| **AWS not found** | `pip install awscli --upgrade` or download from AWS |
| **No credentials** | `aws configure` |
| **Lambda timeout** | `aws lambda update-function-configuration --function-name email-reply-agent-api --timeout 60 --region ap-south-1` |
| **CORS errors** | Lambda URL is CORS-enabled by default |
| **Frontend build fail** | `cd frontend && rm -rf node_modules && npm ci && npm run build` |

---

## 📦 What Gets Deployed

| Component | Type | Location |
|-----------|------|----------|
| Backend API | Lambda Function | `ap-south-1` |
| Session Storage | DynamoDB Table | `ap-south-1` |
| User Preferences | DynamoDB Table | `ap-south-1` |
| File Storage | S3 Bucket | `ap-south-1` |
| Frontend | React App | Amplify / S3 / Local |

---

## 💰 Monthly Cost

- Bedrock API: $0.50
- Lambda: $0.05
- DynamoDB: $1.00
- S3: $0.10
- Amplify: $0.00 (free tier)

**Total: ~$1.65/month** (100 emails)

---

## 🔐 Security Notes

✅ DynamoDB encrypted at rest  
✅ S3 blocks public access  
✅ Lambda has minimal IAM role  
✅ CORS configured correctly  
✅ Environment variables in separate files  

---

## 📚 Full Documentation

- **README.md** — Complete technical reference
- **AUTO_DEPLOY_GUIDE.md** — Detailed deployment guide
- **QUICKSTART.md** — 5-minute quick start

---

## 🎓 Useful Commands

```bash
# Get Lambda function URL
aws lambda get-function-url-config \
  --function-name email-reply-agent-api \
  --region ap-south-1

# Update Lambda code
aws lambda update-function-code \
  --function-name email-reply-agent-api \
  --zip-file fileb://lambda.zip \
  --region ap-south-1

# Update Lambda env vars
aws lambda update-function-configuration \
  --function-name email-reply-agent-api \
  --environment Variables={KEY=VALUE} \
  --region ap-south-1

# View Lambda logs
aws logs tail /aws/lambda/email-reply-agent-api --follow

# Download Lambda logs
aws logs describe-log-streams \
  --log-group-name /aws/lambda/email-reply-agent-api \
  --region ap-south-1
```

---

## ✅ Post-Deploy Checklist

- [ ] Ran `bash scripts/auto-deploy.sh`
- [ ] Got Lambda URL and Frontend build location
- [ ] Deployed frontend to Amplify/S3
- [ ] Set environment variable in Amplify: `VITE_API_BASE_URL`
- [ ] Tested Lambda: `curl <url>/health`
- [ ] Tested Frontend: Visit your app URL
- [ ] Saved deployment URLs for reference

---

## 🚀 You're Ready!

**Everything deployed. Start using the app!**

```bash
# Test locally
cd frontend
npm run dev

# Or access your Amplify/S3 frontend URL
```

Questions? See full documentation in README.md or AUTO_DEPLOY_GUIDE.md

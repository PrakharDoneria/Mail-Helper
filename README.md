# Email Reply & Revision Agent

A mobile-first, serverless PWA for composing and iterating on professional email replies with AI assistance. Built on AWS Bedrock with 21 available language models, supporting multi-modal document uploads and persistent user preferences.

**Region:** `ap-south-1` (AWS Mumbai)  
**Type:** Progressive Web App (PWA)  
**Architecture:** Serverless (Lambda + DynamoDB + S3 + Bedrock)

---

## ✨ Features

### Core Capabilities
- **AI-Powered Email Composition:** Paste incoming email and generate context-aware replies using Bedrock Converse API
- **Iterative Refinement:** Chat-based revision loop — say "make it firmer," "shorten the first paragraph," etc.
- **Multi-Modal Document Support:** Attach PDFs, images, Word docs, Excel sheets, and CSV files for context
- **21 Bedrock Models:** OpenAI (GPT-6.2 Sol default), Anthropic (Claude), Amazon Nova, Google Gemma, DeepSeek
- **Gmail-Ready Copy:** One-click buttons copy formatted HTML or Markdown directly to Gmail (Android & Desktop)

### Smart Preferences
- **Standing Rules:** Define persistent tone, sign-off, formatting, and policy rules applied to all emails
- **Thread History:** Browse and resume previous email threads
- **Automatic Rule Extraction:** System learns user preferences from feedback and suggests saving them

### Offline & Speed
- **Progressive Web App:** Install as native app on mobile/desktop, works offline for session replay
- **Service Worker:** Smart caching strategy with network-first API calls
- **Mobile-First UI:** Optimized for touch, responsive across all screen sizes
- **LocalStorage Persistence:** Thread history and drafts saved locally

---

## 🚀 Quick Start

### Prerequisites
- **AWS Account** with credentials configured (`aws sts get-caller-identity` should work)
- **AWS CLI** installed
- **Node.js** 18+ and npm
- **Python** 3.12+ with pip
- **Git** (for Amplify deployment)

### Auto-Deploy to Production (Recommended)

**Deploy everything with one command:**

```bash
# 1. Clone repository
git clone https://github.com/PrakharDoneria/Mail-Helper
cd Mail-Helper

# 2. Run diagnostic to verify setup
bash scripts/diagnose.sh

# 3. If diagnostic passes, run auto-deploy
bash scripts/auto-deploy.sh

# 4. Deploy frontend to Amplify (optional)
amplify init && amplify add hosting && amplify publish
```

**That's it!** The script will:
- ✅ Create DynamoDB tables (EmailThreads, UserPreferences)
- ✅ Create S3 bucket with 7-day lifecycle
- ✅ Create Lambda IAM role with all permissions
- ✅ Package and deploy Python backend as Lambda
- ✅ Create Lambda Function URL with CORS enabled
- ✅ Build React frontend with Vite
- ✅ Return Lambda Function URL and frontend build location

**Output: Both URLs you need!**

```
📡 Lambda Function URL (Backend API):
   https://xxxxxxxxxxxxx.lambda-url.ap-south-1.on.aws

📱 Frontend Build Location:
   /path/to/Mail Helper/frontend/dist
```

**See [AUTO_DEPLOY_GUIDE.md](AUTO_DEPLOY_GUIDE.md) for detailed steps and [DEPLOY_CHEATSHEET.md](DEPLOY_CHEATSHEET.md) for quick reference.**

---

### Local Development (Alternative)

#### 1. Install Dependencies

```bash
# Backend
cd backend
pip install -r requirements.txt

# Frontend
cd ../frontend
npm install
```

#### 2. Set Environment Variables

```bash
# backend/.env
AWS_REGION=ap-south-1
AWS_ACCOUNT_ID=123456789012  # Replace with your account ID
DYNAMODB_THREADS_TABLE=EmailThreads
DYNAMODB_PREFERENCES_TABLE=UserPreferences
S3_BUCKET_NAME=email-reply-agent-files-123456789012-ap-south-1
DEFAULT_USER_ID=default_father_profile
DEFAULT_MODEL_ID=openai.gpt-6.2-sol

# frontend/.env.local
VITE_API_BASE_URL=http://localhost:8000
```

#### 3. Run Backend Locally

```bash
cd backend
python app.py
# Server runs on http://localhost:8000
```

#### 4. Run Frontend in Development Mode

In a new terminal:

```bash
cd frontend
npm run dev
# Vite runs on http://localhost:5173
```

#### 5. Test Health Check

```bash
curl http://localhost:8000/health
# Expected: {"status":"healthy","region":"ap-south-1","environment":"development"}
```

---

## 📦 Deployment to AWS

### Option 1: Auto-Deploy Script (Fully Automated - Recommended)

The auto-deploy script automates the entire deployment process:

```bash
bash scripts/auto-deploy.sh
```

**What it does:**
1. Verifies prerequisites (AWS CLI, credentials, Node.js, Python)
2. Creates environment files
3. Creates DynamoDB tables (idempotent)
4. Creates S3 bucket with 7-day lifecycle
5. Creates Lambda IAM role with all permissions
6. Packages and deploys Python backend
7. Creates Lambda Function URL with CORS
8. Builds React frontend
9. Returns Lambda URL and frontend build location

**Features:**
- ✅ Idempotent (safe to run multiple times)
- ✅ Handles all edge cases
- ✅ Clear error messages
- ✅ Automatic configuration
- ✅ Returns both URLs

**After script completes:**
```bash
# Option A: Deploy frontend to Amplify (Recommended)
npm install -g @aws-amplify/cli
amplify init
amplify add hosting
amplify publish

# Option B: Deploy frontend to S3
aws s3 sync frontend/dist s3://your-bucket/

# Option C: Run frontend locally
cd frontend
VITE_API_BASE_URL=<lambda-url> npm run dev
```

**Documentation:** See [AUTO_DEPLOY_GUIDE.md](AUTO_DEPLOY_GUIDE.md) and [DEPLOY_CHEATSHEET.md](DEPLOY_CHEATSHEET.md)

---

### Option 2: CloudShell Script (Alternative)

```bash
bash scripts/deploy-cloudshell.sh
```

This is similar to auto-deploy but designed for AWS CloudShell.

---

### Option 3: Manual AWS Console Setup

1. **Create DynamoDB Tables:**
   - Table 1: `EmailThreads` (Partition key: `threadId`, TTL on `ttl` field)
   - Table 2: `UserPreferences` (Partition key: `userId`, Sort key: `ruleId`)

2. **Create S3 Bucket:** `email-reply-agent-files-<account-id>-ap-south-1`
   - Enable block public access
   - Add lifecycle rule: Delete objects after 7 days

3. **Create Lambda Function:**
   - Runtime: Python 3.12
   - Handler: `app.handler`
   - Timeout: 30 seconds
   - Memory: 512 MB
   - Role: Attach policies for DynamoDB, S3, Bedrock, CloudWatch Logs

4. **Create Lambda Function URL:**
   - Auth type: NONE
   - CORS: AllowOrigins=\*, AllowMethods=GET;POST;DELETE;OPTIONS

5. **Set Environment Variables on Lambda:**
   ```
   AWS_REGION=ap-south-1
   DYNAMODB_THREADS_TABLE=EmailThreads
   DYNAMODB_PREFERENCES_TABLE=UserPreferences
   S3_BUCKET_NAME=email-reply-agent-files-<account-id>-ap-south-1
   ```

6. **Deploy Frontend to Amplify:**
   - Create Amplify app > connect GitHub repo
   - Build settings: `npm ci && npm run build`
   - Publish to `frontend/dist`

---

## 📋 Available Models

### OpenAI (Recommended)
- **GPT-6.2 Sol** (Default) — $2.00 / $10.00 per 1M tokens
- **GPT-6.1 Terra** — $1.10 / $5.50 (Mid-tier reasoning)
- **GPT-6.2 Astra** — $8.00 / $40.00 (Flagship)

### Anthropic
- **Claude Haiku 5.5** — $0.10 / $0.50 (Budget)
- **Claude Sonnet 5.5** — $2.00 / $10.00 (Standard)
- **Claude Opus 5.5** — $4.00 / $20.00 (Pro)
- **Claude Fable 5.2** — $10.00 / $50.00 (Flagship)

### Budget & Specialized
- **Amazon Nova Lite** — $0.071 / $0.284
- **Google Gemma 3 12B IT** — $0.11 / $0.34
- **DeepSeek V3.2** — $0.74 / $2.22 (Reasoning)

[Full model catalog in `backend/models_catalog.py`]

---

## 🗂 Project Structure

```
Mail Helper/
├── backend/
│   ├── app.py              # FastAPI + Mangum handler (450 lines)
│   ├── models_catalog.py   # 21 Bedrock models + metadata (280 lines)
│   ├── parsers.py          # PDF, Excel, DOCX, images → Markdown (320 lines)
│   ├── requirements.txt    # Python dependencies
│   └── .env.example        # Environment template
│
├── frontend/
│   ├── index.html
│   ├── package.json
│   ├── vite.config.js
│   ├── tailwind.config.js
│   ├── postcss.config.js
│   ├── src/
│   │   ├── App.jsx         # Main chat interface (450 lines)
│   │   ├── main.jsx
│   │   ├── index.css       # Tailwind + custom styles
│   │   ├── components/
│   │   │   ├── ModelSelector.jsx      # 21 models dropdown (150 lines)
│   │   │   ├── SavedRulesDrawer.jsx   # User preferences (200 lines)
│   │   │   └── ThreadHistoryDrawer.jsx # Session history (150 lines)
│   │   └── utils/
│   │       └── clipboard.js            # Markdown→HTML + copy (200 lines)
│   ├── public/
│   │   ├── manifest.json  # PWA manifest
│   │   ├── sw.js          # Service Worker
│   │   └── .env.example
│   └── dist/              # Build output (Vite)
│
├── scripts/
│   ├── auto-deploy.sh           # Complete auto-deployment (600+ lines)
│   └── deploy-cloudshell.sh     # Alternative AWS CloudShell deployment
│
├── README.md                     # This file
├── AUTO_DEPLOY_GUIDE.md          # Detailed auto-deploy guide (500+ lines)
├── DEPLOY_CHEATSHEET.md          # Quick deployment reference
├── QUICKSTART.md                 # 5-minute quick start guide
├── PROJECT_STRUCTURE.md          # File structure reference
├── DEPLOYMENT_URLS.txt           # Generated after deployment
└── .gitignore
```

---

## 🔌 API Endpoints

Base URL: `https://<lambda-function-url>`

### Chat
**POST** `/chat`
```json
{
  "thread_id": "uuid",
  "user_message": "Make the tone more formal",
  "model_id": "openai.gpt-6.2-sol",
  "user_id": "default_father_profile"
}
```
Response: Thread ID, assistant reply, usage tokens, full message history

### File Upload
**POST** `/upload` (multipart/form-data)
- `file`: Binary file (PDF, image, Excel, DOCX, etc.)
- `thread_id`: Optional thread ID

Returns: Parsed content, S3 key, file summary

### Models Catalog
**GET** `/models`

Returns: All 21 models with pricing, capabilities, recommendations

### User Preferences
**GET** `/preferences?user_id=<userId>`  
**POST** `/preferences` (save new rule)  
**DELETE** `/preferences/<rule_id>`

### Thread History
**GET** `/threads/<thread_id>`

### Health
**GET** `/health`

---

## 💾 Data Storage

### DynamoDB: `EmailThreads`
- **threadId** (PK): UUID
- **title**: Email subject or draft preview
- **originalEmail**: User's pasted email
- **messages**: Array of {role, content, model_id, timestamp}
- **currentDraft**: Latest AI-generated reply
- **updatedAt**: ISO timestamp
- **ttl**: Auto-deletion (30 days)

### DynamoDB: `UserPreferences`
- **userId** (PK): User ID
- **ruleId** (SK): UUID
- **ruleText**: "Always sign off with Best regards, [Name]"
- **category**: tone, signoff, formatting, policy, general
- **createdAt**: ISO timestamp

### S3: Attachment Storage
- **Path:** `threads/{threadId}/{uuid}/{filename}`
- **Lifecycle:** Delete after 7 days
- **Content:** Raw uploaded files

### Browser LocalStorage
- **emailThreads**: Thread history (auto-saved on each update)

---

## 🛠 Development

### Add a New Model
Edit `backend/models_catalog.py`:
```python
BedrockModel(
    tier_order=22,
    tier_name="New Tier",
    display_name="Your Model",
    model_id="provider.model-id",
    pricing_input_per_1m=1.0,
    pricing_output_per_1m=5.0,
    use_case="Description",
    multimodal=True,
    reasoning_capable=True,
    provider="Provider",
),
```

### Parse New Document Type
Edit `backend/parsers.py`, add parser function and update `parse_file()`.

### Customize Frontend
- **Styling:** `frontend/src/index.css` (Tailwind + custom)
- **Components:** `frontend/src/components/`
- **Utilities:** `frontend/src/utils/`

### Cross-Region Fallback
Bedrock API automatically tries:
1. `<model_id>` (ap-south-1)
2. `global.<model_id>` (Global inference profile)
3. `apac.<model_id>` (APAC inference profile)

---

## 🔐 Security

- **API:** Lambda Function URL (no authentication by default; add IAM or API Gateway for production)
- **Data:** Encrypted in S3, DynamoDB uses service-side encryption
- **Storage:** S3 bucket blocks all public access
- **Frontend:** No sensitive data stored in localStorage; session-based only
- **CORS:** Configured for Amplify frontend domain (adjust in production)

**For Production:**
1. Add Cognito or API Gateway authentication
2. Set `CORS` to specific frontend domain
3. Enable API Gateway API key requirements
4. Use VPC endpoints for DynamoDB/S3
5. Enable CloudTrail logging

---

## 🧪 Testing

### Local Integration Test
```bash
# Terminal 1: Start backend
cd backend && python app.py

# Terminal 2: Start frontend
cd frontend && npm run dev

# Terminal 3: Test API
curl -X POST http://localhost:8000/chat \
  -H "Content-Type: application/json" \
  -d '{
    "user_message": "How should I reply to this sales email?",
    "model_id": "openai.gpt-6.2-sol"
  }'
```

### Manual Bedrock Test
```bash
aws bedrock-runtime converse \
  --model-id openai.gpt-6.2-sol \
  --region ap-south-1 \
  --messages '{"role":"user","content":[{"type":"text","text":"Hello"}]}'
```

---

## 🐛 Troubleshooting

### Quick Diagnostic

Before running auto-deploy, verify your AWS setup:

```bash
bash scripts/diagnose.sh
```

This checks:
- AWS CLI installed
- AWS credentials configured
- AWS region set to ap-south-1
- DynamoDB, S3, Lambda, Bedrock access
- Node.js, Python, Git installed

**All green?** Run:
```bash
bash scripts/auto-deploy.sh
```

---

### Common Issues & Solutions

#### "Deployment failed" or "AccessDenied"

**Cause:** AWS permissions not set up  
**Solution:**
1. Run diagnostic: `bash scripts/diagnose.sh`
2. Check which service failed
3. See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for detailed fixes

**Quick fix for permissions:**
```bash
# In AWS Console, attach these policies to your IAM user:
# - AmazonDynamoDBFullAccess
# - AmazonS3FullAccess
# - AWSLambdaFullAccess
# - AmazonBedrockFullAccess
# - IAMFullAccess
```

#### "AWS CLI not found"

```bash
# Install AWS CLI
# macOS: brew install awscli
# Linux: apt-get install awscli
# Windows: Download from https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
```

#### "AWS credentials not configured"

```bash
aws configure
# Enter your Access Key ID, Secret Access Key, region (ap-south-1), output format (json)
```

#### "DynamoDB table creation timeout"

```bash
# Wait a bit and try again
sleep 30
bash scripts/auto-deploy.sh

# Or check AWS Console to see if table was actually created
aws dynamodb list-tables --region ap-south-1
```

---

### Auto-Deploy Specific Issues

| Error | Cause | Solution |
|-------|-------|----------|
| **Exit code 252** | DynamoDB creation failed | Check TROUBLESHOOTING.md |
| **AccessDenied** | Insufficient IAM permissions | Add required policies |
| **Service unavailable** | Service not in region | Change region or enable service |
| **Timeout** | Long-running operation | Wait and retry |
| **Credentials not configured** | AWS not set up | Run `aws configure` |

---

### General AWS Issues

| Issue | Solution |
|-------|----------|
| **Lambda timeout** | Increase timeout: `aws lambda update-function-configuration --function-name email-reply-agent-api --timeout 60 --region ap-south-1` |
| **Bedrock model not available** | Check region (ap-south-1) and model status in AWS Console |
| **S3 upload fails** | Verify Lambda IAM role has S3 permissions |
| **DynamoDB throttling** | Using PAY_PER_REQUEST (auto-scaling, no provisioning needed) |
| **CORS errors** | Lambda URL is CORS-enabled by default; check frontend `VITE_API_BASE_URL` |
| **PWA not installing** | Ensure `manifest.json` and `sw.js` are served correctly |

---

### Verification Commands

After deployment:

```bash
# Test Lambda
curl https://<lambda-url>/health

# View Lambda logs
aws logs tail /aws/lambda/email-reply-agent-api --follow

# Check resources
aws dynamodb list-tables --region ap-south-1
aws s3 ls | grep email-reply-agent
aws lambda list-functions --region ap-south-1 | grep email-reply-agent-api
```

---

**See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for detailed troubleshooting guide.**

---

## 📈 Cost Estimates

**Monthly (Moderate Usage: 100 emails/month, avg 2KB input, 1KB output):**
- **Bedrock:** ~$0.50 (varies by model)
- **Lambda:** ~$0.05 (invocations + compute)
- **DynamoDB:** ~$1.00 (on-demand)
- **S3:** <$0.10 (storage + requests)
- **Amplify:** ~$0.00 (free tier up to 15 GB bandwidth)

**Total: ~$1.65/month**

---

## 📚 Documentation

### Deployment & Setup
- **[AUTO_DEPLOY_GUIDE.md](AUTO_DEPLOY_GUIDE.md)** — Complete auto-deployment guide with troubleshooting (500+ lines)
- **[DEPLOY_CHEATSHEET.md](DEPLOY_CHEATSHEET.md)** — Quick reference card for deployment commands
- **[QUICKSTART.md](QUICKSTART.md)** — 5-minute quick start guide
- **[PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md)** — Detailed project file structure and data flow

### External Resources
- [AWS Bedrock Converse API](https://docs.aws.amazon.com/bedrock/latest/userguide/using-the-converse-api.html)
- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [React Documentation](https://react.dev)
- [Tailwind CSS](https://tailwindcss.com)
- [AWS Amplify](https://aws.amazon.com/amplify/)
- [Vite](https://vitejs.dev)

---

## 📝 License

MIT License — See LICENSE file

---

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

## 🎉 Thanks

Built with ❤️ for efficient email composition using AWS Bedrock and serverless architecture.

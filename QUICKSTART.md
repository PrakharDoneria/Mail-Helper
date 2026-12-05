# Email Reply Agent — Quick Start Guide

## 🚀 Get Started in 5 Minutes

### Step 1: Deploy to AWS (One Command)

```bash
# From project root
bash scripts/deploy-cloudshell.sh
```

This script:
- ✅ Creates DynamoDB tables
- ✅ Creates S3 bucket (7-day lifecycle)
- ✅ Sets up Lambda with Function URL
- ✅ Packages and deploys backend
- ✅ Builds React frontend

**Output:** Lambda Function URL for your API

### Step 2: Set Up Frontend Hosting (AWS Amplify)

```bash
# Install Amplify CLI
npm install -g @aws-amplify/cli

# Initialize
amplify init
# Choose region: ap-south-1

# Add hosting
amplify add hosting
# Choose: Amplify Hosting > Continuous deployments (Git-based)

# Deploy
amplify publish
```

**In Amplify Console:**
- App settings > Environment variables
- Add: `VITE_API_BASE_URL=<Your-Lambda-URL>`
- Redeploy

### Step 3: Use the App

1. Open your Amplify app URL
2. Paste an email or type a request
3. Select an AI model (default: OpenAI GPT-6.2 Sol)
4. Get a reply, iterate with chat
5. Click "Copy Formatted" or "Copy Markdown"
6. Paste into Gmail

---

## 📱 Local Development

### Terminal 1: Backend
```bash
cd backend
pip install -r requirements.txt
python app.py
# Server on http://localhost:8000
```

### Terminal 2: Frontend
```bash
cd frontend
npm install
npm run dev
# App on http://localhost:5173
```

### Test API
```bash
curl -X POST http://localhost:8000/chat \
  -H "Content-Type: application/json" \
  -d '{
    "user_message": "Make this more professional",
    "model_id": "openai.gpt-6.2-sol"
  }'
```

---

## 🎯 Key Features

| Feature | Location |
|---------|----------|
| **AI Model Selection** | Dropdown at top of page |
| **Saved Rules** | Menu → "Saved Rules" |
| **Thread History** | Menu → "Thread History" |
| **File Attachments** | "Attach Files" button |
| **Copy to Gmail** | "Copy Formatted" or "Copy Markdown" buttons |

---

## 📊 Available Models

**Budget:** Nova Lite, Gemma 3, GPT-6 Luna, Claude Haiku (~$0.10-0.30/M)  
**Standard:** GPT-6.2 Sol (default), Claude Sonnet (~$2.00/M)  
**Pro:** Claude Opus (~$4.00/M)  
**Flagship:** GPT-6.2 Astra, Claude Fable 5.2 (~$8-10/M)

[Full catalog → see `backend/models_catalog.py`]

---

## 🔄 Workflow

```
1. Paste Email
   ↓
2. Choose Model & Attachments (optional)
   ↓
3. Click Send
   ↓
4. Get AI Reply
   ↓
5. Iterate ("Make it shorter", "Add more details", etc.)
   ↓
6. Copy Formatted or Markdown
   ↓
7. Paste into Gmail
```

---

## 🛠 Useful Commands

| Task | Command |
|------|---------|
| **Local backend** | `cd backend && python app.py` |
| **Local frontend** | `cd frontend && npm run dev` |
| **Build frontend** | `cd frontend && npm run build` |
| **Deploy AWS** | `bash scripts/deploy-cloudshell.sh` |
| **Check Lambda** | `aws lambda list-functions --region ap-south-1` |
| **View logs** | `aws logs tail /aws/lambda/email-reply-agent-api --follow` |

---

## 🔐 Secure Your API (Optional)

Add authentication to Lambda Function URL:

```bash
# Create API Gateway
aws apigateway create-rest-api --name email-reply-agent

# Add Cognito authorizer
aws apigateway create-authorizer --rest-api-id <api-id> \
  --name cognito-authorizer \
  --type COGNITO_USER_POOLS \
  --provider-arn <cognito-pool-arn>
```

See README.md for detailed setup.

---

## 💾 Data Storage

- **Threads:** DynamoDB (auto-deletes after 30 days)
- **Preferences:** DynamoDB (persistent)
- **Attachments:** S3 (auto-deletes after 7 days)
- **Session History:** Browser localStorage

---

## 🐛 Troubleshooting

**Lambda timeout?**
→ Increase timeout: `aws lambda update-function-configuration --function-name email-reply-agent-api --timeout 60`

**Model not available?**
→ Check region: `aws bedrock describe-foundation-models --region ap-south-1`

**CORS error?**
→ Check Lambda Function URL CORS settings in AWS Console

**Frontend won't load?**
→ Verify `VITE_API_BASE_URL` environment variable in Amplify

---

## 📞 Support

- **Backend Issues:** Check `backend/app.py` and CloudWatch logs
- **Frontend Issues:** Browser console (F12) and `frontend/src/App.jsx`
- **AWS Issues:** AWS Console, CloudTrail, service health dashboard
- **Full Docs:** See `README.md`

---

## 🎉 Next Steps

1. ✅ Deploy to AWS (`bash scripts/deploy-cloudshell.sh`)
2. ✅ Set up Amplify hosting
3. 🔄 Customize model selection / add new models
4. 🔄 Add authentication (optional)
5. 🔄 Enable CloudTrail for audit logs

**Happy composing!** ✉️

# Project Structure & File Guide

## 📁 Complete Directory Layout

```
Mail Helper/
├── README.md ............................ Comprehensive technical documentation
├── QUICKSTART.md ........................ 5-minute setup guide
├── PROJECT_STRUCTURE.md ................. This file
├── .gitignore ........................... Git ignore patterns
│
├── backend/ ............................ Python FastAPI backend
│   ├── app.py .......................... FastAPI + Mangum handler (450 lines)
│   │                                      - /chat endpoint (Bedrock integration)
│   │                                      - /upload endpoint (file parsing)
│   │                                      - /preferences endpoints (user rules)
│   │                                      - /models endpoint (model catalog)
│   │                                      - /threads endpoint (session history)
│   │                                      - /health endpoint
│   │                                      - DynamoDB integration
│   │                                      - S3 file upload handling
│   │
│   ├── models_catalog.py .............. Bedrock models catalog (280 lines)
│   │                                      - 21 models (OpenAI, Anthropic, Amazon, Google, DeepSeek)
│   │                                      - Pricing estimates
│   │                                      - Capability metadata
│   │                                      - Helper functions for filtering
│   │
│   ├── parsers.py ..................... Multi-format document parsing (320 lines)
│   │                                      - Text (.txt, .md)
│   │                                      - Images (.png, .jpg, .jpeg, .webp, .gif)
│   │                                      - PDFs (Bedrock blocks + fallback extraction)
│   │                                      - Spreadsheets (.xlsx, .xls, .csv) → Markdown
│   │                                      - Word (.docx) → Structured Markdown
│   │                                      - ParsedContent dataclass
│   │                                      - Bedrock content block builder
│   │
│   ├── requirements.txt ............... Python dependencies (pinned versions)
│   │                                      - fastapi==0.109.0
│   │                                      - mangum==0.26.0
│   │                                      - boto3==1.34.37
│   │                                      - pypdf==4.0.1
│   │                                      - openpyxl==3.11.5
│   │                                      - pandas==2.2.0
│   │                                      - python-docx==0.8.11
│   │                                      - And more...
│   │
│   └── .env.example ................... Environment configuration template
│
├── frontend/ .......................... React + Vite + Tailwind PWA
│   ├── index.html ..................... Entry point with manifest link
│   ├── package.json ................... NPM configuration & dependencies
│   │                                      - react, react-dom
│   │                                      - react-markdown, remark-gfm
│   │                                      - lucide-react (icons)
│   │                                      - vite (build tool)
│   │                                      - tailwindcss
│   │
│   ├── vite.config.js ................ Vite build configuration
│   │                                      - React plugin
│   │                                      - API base URL definition
│   │                                      - Build output settings
│   │
│   ├── tailwind.config.js ............ Tailwind CSS configuration
│   │                                      - Color customization
│   │                                      - Theme extensions
│   │
│   ├── postcss.config.js ............ PostCSS configuration (Tailwind)
│   │
│   ├── .env.example ................. Environment template
│   │                                      - VITE_API_BASE_URL
│   │
│   ├── src/
│   │   ├── main.jsx ................. App entry point & PWA boot
│   │   │                               - Service Worker registration
│   │   │                               - React root mount
│   │   │
│   │   ├── App.jsx ................. Main application component (450 lines)
│   │   │                               - Chat interface
│   │   │                               - File uploads
│   │   │                               - Thread management
│   │   │                               - Message display
│   │   │                               - Copy buttons
│   │   │                               - API integration
│   │   │                               - Error handling
│   │   │                               - Loading states
│   │   │
│   │   ├── index.css ............... Global styles & Tailwind directives
│   │   │                               - Base layer (HTML resets)
│   │   │                               - Component layer (.btn-primary, .card, etc.)
│   │   │                               - Utilities layer (Tailwind)
│   │   │                               - Mobile-first responsive adjustments
│   │   │
│   │   ├── components/
│   │   │   ├── ModelSelector.jsx ... Model selection dropdown (150 lines)
│   │   │   │                            - 21 models grouped by provider
│   │   │   │                            - Pricing & capability display
│   │   │   │                            - OpenAI prioritized
│   │   │   │                            - API integration for model fetching
│   │   │   │
│   │   │   ├── SavedRulesDrawer.jsx . User preferences drawer (200 lines)
│   │   │   │                            - View saved rules
│   │   │   │                            - Add new rules
│   │   │   │                            - Delete rules
│   │   │   │                            - 5 categories
│   │   │   │                            - Creation timestamps
│   │   │   │                            - Side drawer UI
│   │   │   │
│   │   │   └── ThreadHistoryDrawer.jsx Thread history drawer (150 lines)
│   │   │                                 - Browse previous threads
│   │   │                                 - Sort by recency
│   │   │                                 - Quick thread switching
│   │   │                                 - Delete with confirmation
│   │   │
│   │   └── utils/
│   │       └── clipboard.js ........ Clipboard utilities (200 lines)
│   │                                - Markdown → HTML conversion
│   │                                - Dual-format copy (HTML + plain text)
│   │                                - Gmail-compatible formatting
│   │                                - Code blocks with highlighting
│   │                                - Legacy browser fallback
│   │                                - Utility functions
│   │
│   ├── public/
│   │   ├── manifest.json ........... PWA manifest
│   │   │                            - App metadata
│   │   │                            - Icons configuration
│   │   │                            - Display settings
│   │   │
│   │   └── sw.js ................... Service Worker
│   │                                - Cache management
│   │                                - Offline support
│   │                                - Network-first strategy
│   │
│   └── dist/ ........................ Build output (created by Vite)
│
├── scripts/
│   └── deploy-cloudshell.sh ........ AWS deployment script (200 lines)
│                                       - Idempotent infrastructure provisioning
│                                       - DynamoDB table creation
│                                       - S3 bucket setup
│                                       - Lambda IAM role
│                                       - Function packaging & deployment
│                                       - Function URL creation
│                                       - Frontend build
│                                       - Amplify integration (optional)
│
└── [Generated during build]
    ├── backend/__pycache__/ ........ Python bytecode (ignored)
    ├── frontend/node_modules/ ...... NPM packages (ignored)
    └── frontend/dist/ ............. Built frontend (Vite output)
```

---

## 📝 File Purpose Summary

### Backend Files (Python)

| File | Lines | Purpose |
|------|-------|---------|
| app.py | 450 | FastAPI server + Lambda handler + API endpoints |
| models_catalog.py | 280 | 21 Bedrock models catalog |
| parsers.py | 320 | Multi-format document parsing |
| requirements.txt | 15 | Python dependencies (pinned) |
| .env.example | 10 | Environment configuration template |

**Total Backend:** ~1,075 lines

### Frontend Files (React/JavaScript)

| File | Lines | Purpose |
|------|-------|---------|
| App.jsx | 450 | Main chat interface |
| ModelSelector.jsx | 150 | 21-model dropdown selector |
| SavedRulesDrawer.jsx | 200 | User preferences management |
| ThreadHistoryDrawer.jsx | 150 | Thread history browsing |
| clipboard.js | 200 | Markdown→HTML + copy utilities |
| index.css | 50 | Global styles + Tailwind |
| main.jsx | 15 | App entry point |

**Total Frontend Code:** ~1,215 lines

### Configuration Files

| File | Purpose |
|------|---------|
| package.json | NPM dependencies & scripts |
| vite.config.js | Vite build configuration |
| tailwind.config.js | Tailwind CSS customization |
| postcss.config.js | PostCSS for Tailwind |
| index.html | HTML entry point |
| manifest.json | PWA metadata |
| sw.js | Service Worker code |
| .gitignore | Git ignore patterns |
| .env.example (backend) | Backend environment template |
| .env.example (frontend) | Frontend environment template |

**Total Config:** ~10 files

### Documentation

| File | Lines | Purpose |
|------|-------|---------|
| README.md | 500+ | Complete technical reference |
| QUICKSTART.md | 150+ | 5-minute setup guide |
| PROJECT_STRUCTURE.md | This | File structure reference |

**Total Documentation:** ~700+ lines

---

## 🔄 Data Flow

### User Input Flow
```
1. User types/pastes email
   ↓
2. Selects model & attachments
   ↓
3. Clicks Send
   ↓
4. App.jsx sends POST /chat
   ↓
5. Backend processes request
   ↓
6. Bedrock Converse API called
   ↓
7. Response streamed back
   ↓
8. UI displays reply
   ↓
9. User clicks "Copy Formatted"
   ↓
10. clipboard.js converts Markdown→HTML
    ↓
11. Clipboard API copies dual-format
    ↓
12. User pastes into Gmail
```

### File Upload Flow
```
1. User selects attachment
   ↓
2. File input change handler
   ↓
3. FormData created
   ↓
4. POST /upload to backend
   ↓
5. parsers.py identifies format
   ↓
6. Format-specific parser called
   ↓
7. File uploaded to S3
   ↓
8. Parsed content returned
   ↓
9. File preview shown in UI
```

### Preference Management Flow
```
1. User gives feedback
   ↓
2. System extracts preference
   ↓
3. Lightweight Claude Haiku call
   ↓
4. Rule generated
   ↓
5. Toast: "Saved rule"
   ↓
6. POST /preferences saves to DynamoDB
   ↓
7. Next chat includes rule in system prompt
```

---

## 🔐 Sensitive Files

| File | Type | Action |
|------|------|--------|
| .env | Local | ⚠️ Not committed (use .env.example) |
| .env.local | Local | ⚠️ Not committed |
| AWS credentials | System | ⚠️ Use ~/.aws/credentials |

---

## 🚀 Build Outputs

### After `npm run build` (Frontend)
```
frontend/dist/
├── index.html ...................... Minified HTML
├── assets/
│   ├── index-HASH.js ............... Bundled JavaScript (minified)
│   ├── index-HASH.css .............. Bundled CSS (minified)
│   └── [other assets]
└── manifest.json ................... PWA manifest
```

### After `bash scripts/deploy-cloudshell.sh`
```
/tmp/lambda-function.zip ........... Lambda deployment package
  ├── app.py
  ├── models_catalog.py
  ├── parsers.py
  └── python/ ...................... Installed dependencies
```

---

## 📦 Dependencies Summary

### Backend Dependencies
- **Framework:** FastAPI (web), Mangum (Lambda adapter)
- **AWS:** Boto3 (DynamoDB, S3, Bedrock)
- **Parsing:** PyPDF, OpenPyXL, python-docx
- **Data:** Pydantic, pandas
- **Utils:** python-dotenv, python-multipart

### Frontend Dependencies
- **Framework:** React (UI)
- **Rendering:** react-markdown, remark-gfm (Markdown)
- **Icons:** lucide-react
- **Build:** Vite
- **Styling:** Tailwind CSS
- **Utils:** clsx (CSS class builder)

### DevOps
- **CLI:** AWS CLI (deployment)
- **Tools:** bash, zip, npm, pip

---

## 🔗 Key Relationships

```
App.jsx
├── imports ModelSelector.jsx
├── imports SavedRulesDrawer.jsx
├── imports ThreadHistoryDrawer.jsx
├── imports clipboard.js utilities
└── calls app.py endpoints

ModelSelector.jsx
└── calls /models endpoint (gets models_catalog)

SavedRulesDrawer.jsx
└── calls /preferences endpoints (DynamoDB)

ThreadHistoryDrawer.jsx
└── uses localStorage (browser storage)

App.jsx /chat
└── calls app.py:chat() handler
    ├── calls bedrock_client.converse()
    ├── saves to DynamoDB:EmailThreads
    └── applies rules from DynamoDB:UserPreferences

App.jsx /upload
└── calls app.py:upload() handler
    ├── calls parsers.py:parse_file()
    └── uploads to S3
```

---

## 🎯 Configuration Checklist

### Backend Setup
- [ ] Copy `.env.example` to `.env`
- [ ] Fill in AWS credentials
- [ ] Set AWS_REGION to ap-south-1
- [ ] Set table names
- [ ] Set S3 bucket name

### Frontend Setup
- [ ] Copy `.env.example` to `.env.local`
- [ ] Set VITE_API_BASE_URL to Lambda Function URL
- [ ] Run `npm install`
- [ ] Run `npm run build`

### AWS Deployment
- [ ] Run `bash scripts/deploy-cloudshell.sh`
- [ ] Get Lambda Function URL
- [ ] Set up Amplify
- [ ] Configure environment variables
- [ ] Deploy

---

## 📊 Statistics

| Category | Count |
|----------|-------|
| Python files | 3 |
| JavaScript/JSX files | 7 |
| Configuration files | 8 |
| Documentation files | 3 |
| **Total files** | 21+ |
| **Total lines of code** | ~3,500+ |
| **Bedrock models** | 21 |
| **Document formats** | 9 |
| **API endpoints** | 6 |
| **React components** | 5 |
| **DynamoDB tables** | 2 |
| **AWS services** | 5 (Bedrock, Lambda, DynamoDB, S3, Amplify) |

---

## 🎓 Learning Resources

- **FastAPI Docs:** https://fastapi.tiangolo.com
- **React Docs:** https://react.dev
- **AWS Bedrock:** https://docs.aws.amazon.com/bedrock/
- **Tailwind CSS:** https://tailwindcss.com
- **Vite:** https://vitejs.dev
- **PWA Guide:** https://web.dev/progressive-web-apps/

---

This structure provides a complete, production-ready serverless application with clear separation of concerns, comprehensive documentation, and deployment automation.

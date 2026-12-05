"""
FastAPI backend for Email Reply & Revision Agent.
Handles chat, thread management, user preferences, file uploads, and Bedrock Converse API routing.
Runs on AWS Lambda via Mangum with Function URL support.
"""

import os
import json
import uuid
from datetime import datetime, timedelta
from typing import Optional
from decimal import Decimal

import boto3
from fastapi import FastAPI, HTTPException, UploadFile, File, Form
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from mangum import Mangum
from models_catalog import MODELS_CATALOG, DEFAULT_MODEL_ID, get_model_by_id
from parsers import parse_file, build_bedrock_content_block

# ============================================================================
# Configuration
# ============================================================================

AWS_REGION = os.getenv("AWS_REGION", "ap-south-1")
DYNAMODB_THREADS_TABLE = os.getenv("DYNAMODB_THREADS_TABLE", "EmailThreads")
DYNAMODB_PREFERENCES_TABLE = os.getenv("DYNAMODB_PREFERENCES_TABLE", "UserPreferences")
S3_BUCKET_NAME = os.getenv("S3_BUCKET_NAME", "email-reply-agent-files")
DEFAULT_USER_ID = os.getenv("DEFAULT_USER_ID", "default_father_profile")
ENVIRONMENT = os.getenv("ENVIRONMENT", "development")
DEBUG = os.getenv("DEBUG", "false").lower() == "true"

# Initialize AWS clients
dynamodb = boto3.resource("dynamodb", region_name=AWS_REGION)
bedrock_client = boto3.client("bedrock-runtime", region_name=AWS_REGION)
s3_client = boto3.client("s3", region_name=AWS_REGION)

# DynamoDB tables
threads_table = dynamodb.Table(DYNAMODB_THREADS_TABLE)
preferences_table = dynamodb.Table(DYNAMODB_PREFERENCES_TABLE)

# ============================================================================
# Pydantic Models
# ============================================================================

class Message(BaseModel):
    """Represents a single message in a thread."""
    role: str = Field(..., description="'user' or 'assistant'")
    content: str
    model_id: Optional[str] = None
    timestamp: Optional[str] = None


class ChatRequest(BaseModel):
    """Request body for chat completion."""
    thread_id: Optional[str] = None
    user_message: str
    model_id: str = DEFAULT_MODEL_ID
    user_id: str = DEFAULT_USER_ID
    system_prompt_override: Optional[str] = None


class ChatResponse(BaseModel):
    """Response from chat completion."""
    thread_id: str
    assistant_message: str
    model_id: str
    usage: dict
    messages: list[Message]
    draft: str


class RuleRequest(BaseModel):
    """Request to save a user preference rule."""
    rule_text: str
    category: str = Field(default="general", description="tone, signoff, formatting, policy")
    user_id: str = DEFAULT_USER_ID


class RuleResponse(BaseModel):
    """Response after saving a rule."""
    rule_id: str
    created_at: str


class PreferencesResponse(BaseModel):
    """List of saved user preferences."""
    rules: list[dict]


# ============================================================================
# FastAPI App Setup
# ============================================================================

app = FastAPI(
    title="Email Reply Agent API",
    description="Serverless API for email composition with Bedrock AI",
    version="1.0.0",
)

# CORS configuration for Amplify frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:5173",  # Local Vite dev
        "http://localhost:3000",  # Alt dev port
        "*",  # Allow all origins in development; restrict in production
    ],
    allow_credentials=True,
    allow_methods=["*"],
    expose_headers=["*"],
)

# ============================================================================
# Bedrock Routing with Cross-Region Fallback
# ============================================================================

async def invoke_bedrock_with_fallback(
    model_id: str,
    messages: list[dict],
    system_prompt: str,
    max_tokens: int = 2000,
) -> dict:
    """
    Invoke Bedrock Converse API with automatic cross-region fallback.
    If model fails in ap-south-1, tries global.<modelId> and apac.<modelId>.
    """
    model_ids_to_try = [model_id]
    
    # Add cross-region inference profiles if needed
    if not model_id.startswith("global.") and not model_id.startswith("apac."):
        model_ids_to_try.extend([
            f"global.{model_id}",
            f"apac.{model_id}",
        ])
    
    last_error = None
    
    for attempt_model_id in model_ids_to_try:
        try:
            response = bedrock_client.converse(
                modelId=attempt_model_id,
                system=[{"type": "text", "text": system_prompt}],
                messages=messages,
                inferenceConfig={
                    "maxTokens": max_tokens,
                    "temperature": 0.7,
                    "topP": 0.95,
                },
            )
            return response
        except bedrock_client.exceptions.ValidationException as e:
            last_error = e
            continue
        except Exception as e:
            last_error = e
            raise HTTPException(
                status_code=500,
                detail=f"Bedrock API error: {str(e)}",
            )
    
    raise HTTPException(
        status_code=500,
        detail=f"Model {model_id} not available. Last error: {str(last_error)}",
    )


# ============================================================================
# DynamoDB Helpers
# ============================================================================

def get_user_preferences(user_id: str) -> list[dict]:
    """Fetch all stored preferences for a user."""
    try:
        response = preferences_table.query(
            KeyConditionExpression="userId = :uid",
            ExpressionAttributeValues={":uid": user_id},
        )
        return response.get("Items", [])
    except Exception as e:
        print(f"Error fetching preferences: {e}")
        return []


def save_user_rule(user_id: str, rule_text: str, category: str) -> str:
    """Save a user preference rule."""
    rule_id = str(uuid.uuid4())
    try:
        preferences_table.put_item(
            Item={
                "userId": user_id,
                "ruleId": rule_id,
                "ruleText": rule_text,
                "category": category,
                "createdAt": datetime.utcnow().isoformat(),
            }
        )
        return rule_id
    except Exception as e:
        print(f"Error saving rule: {e}")
        raise


def get_or_create_thread(thread_id: Optional[str] = None) -> str:
    """Get existing thread ID or create a new one."""
    if thread_id:
        return thread_id
    return str(uuid.uuid4())


def load_thread(thread_id: str) -> dict:
    """Load thread from DynamoDB."""
    try:
        response = threads_table.get_item(Key={"threadId": thread_id})
        item = response.get("Item", {})
        
        # Convert messages from DynamoDB format
        messages = item.get("messages", [])
        
        return {
            "threadId": thread_id,
            "title": item.get("title", "Untitled"),
            "originalEmail": item.get("originalEmail", ""),
            "attachmentsSummary": item.get("attachmentsSummary", ""),
            "messages": messages,
            "currentDraft": item.get("currentDraft", ""),
            "updatedAt": item.get("updatedAt", ""),
        }
    except Exception as e:
        print(f"Error loading thread: {e}")
        return {
            "threadId": thread_id,
            "title": "New Thread",
            "originalEmail": "",
            "attachmentsSummary": "",
            "messages": [],
            "currentDraft": "",
        }


def save_thread(
    thread_id: str,
    messages: list[dict],
    current_draft: str,
    original_email: str = "",
    title: str = "",
    attachments_summary: str = "",
) -> None:
    """Save thread to DynamoDB with TTL."""
    try:
        # Calculate TTL (30 days from now)
        ttl = int((datetime.utcnow() + timedelta(days=30)).timestamp())
        
        threads_table.put_item(
            Item={
                "threadId": thread_id,
                "title": title or "Untitled",
                "originalEmail": original_email,
                "attachmentsSummary": attachments_summary,
                "messages": messages,
                "currentDraft": current_draft,
                "updatedAt": datetime.utcnow().isoformat(),
                "ttl": ttl,
            }
        )
    except Exception as e:
        print(f"Error saving thread: {e}")


# ============================================================================
# API Endpoints
# ============================================================================

@app.get("/health")
async def health_check():
    """Health check endpoint."""
    return {
        "status": "healthy",
        "region": AWS_REGION,
        "environment": ENVIRONMENT,
    }


@app.get("/models")
async def list_models():
    """Return all available models with metadata."""
    return {
        "models": [
            {
                "tier_order": m.tier_order,
                "tier_name": m.tier_name,
                "display_name": m.display_name,
                "model_id": m.model_id,
                "pricing_input_per_1m": m.pricing_input_per_1m,
                "pricing_output_per_1m": m.pricing_output_per_1m,
                "use_case": m.use_case,
                "multimodal": m.multimodal,
                "reasoning_capable": m.reasoning_capable,
                "provider": m.provider,
            }
            for m in MODELS_CATALOG
        ],
        "default_model_id": DEFAULT_MODEL_ID,
    }


@app.post("/chat", response_model=ChatResponse)
async def chat(request: ChatRequest):
    """
    Main chat endpoint: accepts user message, processes with Bedrock, returns reply.
    """
    # Validate model
    model_info = get_model_by_id(request.model_id)
    if not model_info:
        raise HTTPException(status_code=400, detail=f"Model {request.model_id} not found")
    
    # Get or create thread
    thread_id = get_or_create_thread(request.thread_id)
    thread = load_thread(thread_id)
    
    # Build message history
    messages = thread.get("messages", [])
    
    # Add user message
    user_msg = {
        "role": "user",
        "content": request.user_message,
    }
    messages.append(user_msg)
    
    # Build Bedrock messages format
    bedrock_messages = []
    for msg in messages:
        bedrock_messages.append({
            "role": msg.get("role", "user"),
            "content": [{"type": "text", "text": msg.get("content", "")}],
        })
    
    # Fetch user preferences for system prompt
    preferences = get_user_preferences(request.user_id)
    preferences_text = "\n".join([
        f"- {p.get('ruleText', '')}"
        for p in preferences
        if p.get("category") in ["tone", "signoff", "formatting", "policy"]
    ])
    
    # Build system prompt
    system_prompt = request.system_prompt_override or f"""You are an expert email composition assistant. 
Your role is to help craft clear, professional, and effective email replies.

## User Preferences & Standing Rules:
{preferences_text if preferences_text else "No standing rules configured."}

## Instructions:
1. Generate clear, professional email replies in Markdown format.
2. Use proper structure with paragraphs, bullet points, and emphasis.
3. Respect all standing user rules and preferences above.
4. Keep replies concise yet complete.
5. Always maintain professional tone unless explicitly instructed otherwise.

Output your reply in clean Markdown."""
    
    # Invoke Bedrock
    bedrock_response = await invoke_bedrock_with_fallback(
        model_id=request.model_id,
        messages=bedrock_messages,
        system_prompt=system_prompt,
        max_tokens=2000,
    )
    
    # Extract response
    assistant_message = ""
    usage = {}
    
    if "output" in bedrock_response:
        output_content = bedrock_response["output"].get("message", {}).get("content", [])
        if output_content and isinstance(output_content, list):
            assistant_message = output_content[0].get("text", "")
    
    if "usage" in bedrock_response:
        usage = {
            "inputTokens": bedrock_response["usage"].get("inputTokens", 0),
            "outputTokens": bedrock_response["usage"].get("outputTokens", 0),
        }
    
    # Add assistant message to history
    messages.append({
        "role": "assistant",
        "content": assistant_message,
        "model_id": request.model_id,
        "timestamp": datetime.utcnow().isoformat(),
    })
    
    # Save thread
    save_thread(
        thread_id=thread_id,
        messages=messages,
        current_draft=assistant_message,
        original_email=thread.get("originalEmail", ""),
        title=thread.get("title", ""),
        attachments_summary=thread.get("attachmentsSummary", ""),
    )
    
    return ChatResponse(
        thread_id=thread_id,
        assistant_message=assistant_message,
        model_id=request.model_id,
        usage=usage,
        messages=[Message(**m) for m in messages],
        draft=assistant_message,
    )


@app.post("/upload")
async def upload_file(
    file: UploadFile = File(...),
    thread_id: Optional[str] = Form(None),
):
    """
    Upload and parse a document attachment.
    Returns parsed content and S3 URL for temporary storage.
    """
    try:
        # Read file content
        content = await file.read()
        
        # Parse file
        parsed = parse_file(content, file.filename)
        
        # Upload to S3 for temporary storage
        s3_key = f"threads/{thread_id or 'temp'}/{uuid.uuid4()}/{file.filename}"
        s3_client.put_object(
            Bucket=S3_BUCKET_NAME,
            Key=s3_key,
            Body=content,
            ContentType=file.content_type,
        )
        
        return {
            "filename": file.filename,
            "content_type": parsed.mime_type,
            "s3_key": s3_key,
            "parsed": parsed.to_dict(),
            "summary": f"Parsed {parsed.content_type}: {file.filename}",
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Upload error: {str(e)}")


@app.post("/preferences", response_model=RuleResponse)
async def save_preference(request: RuleRequest):
    """Save a user preference rule (extracted from chat feedback)."""
    rule_id = save_user_rule(
        user_id=request.user_id,
        rule_text=request.rule_text,
        category=request.category,
    )
    return RuleResponse(
        rule_id=rule_id,
        created_at=datetime.utcnow().isoformat(),
    )


@app.get("/preferences")
async def get_preferences(user_id: str = DEFAULT_USER_ID):
    """Fetch all saved preferences for a user."""
    rules = get_user_preferences(user_id)
    return PreferencesResponse(rules=rules)


@app.delete("/preferences/{rule_id}")
async def delete_preference(rule_id: str, user_id: str = DEFAULT_USER_ID):
    """Delete a saved preference rule."""
    try:
        preferences_table.delete_item(
            Key={
                "userId": user_id,
                "ruleId": rule_id,
            }
        )
        return {"success": True, "rule_id": rule_id}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@app.get("/threads/{thread_id}")
async def get_thread(thread_id: str):
    """Fetch a thread's full history and draft."""
    thread = load_thread(thread_id)
    return thread


# ============================================================================
# Lambda Handler
# ============================================================================

handler = Mangum(app, lifespan="off")

# Local development
if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000, reload=True)

"""
Multi-format document parsers for text, images, PDFs, spreadsheets, and Word docs.
Converts all formats to Markdown or Bedrock-compatible content blocks.
"""

import io
import base64
from pathlib import Path
from typing import Optional, Union, Literal
from dataclasses import dataclass

import pandas as pd
from pypdf import PdfReader
from docx import Document


@dataclass
class ParsedContent:
    """Represents parsed document content."""
    content_type: Literal["text", "image", "document_block"]
    mime_type: str
    data: Union[str, bytes]  # For text: str; for images/pdfs: base64 or bytes
    filename: Optional[str] = None
    metadata: dict = None

    def to_dict(self) -> dict:
        """Convert to dictionary for JSON serialization."""
        if self.content_type == "image":
            # Images are base64 encoded for JSON
            data = self.data if isinstance(self.data, str) else base64.b64encode(self.data).decode()
        else:
            data = self.data if isinstance(self.data, str) else self.data.decode()
        
        return {
            "content_type": self.content_type,
            "mime_type": self.mime_type,
            "data": data,
            "filename": self.filename,
            "metadata": self.metadata or {},
        }


def parse_text_file(content: Union[str, bytes]) -> ParsedContent:
    """Parse plain text (.txt) files."""
    if isinstance(content, bytes):
        text = content.decode("utf-8", errors="replace")
    else:
        text = content
    
    return ParsedContent(
        content_type="text",
        mime_type="text/plain",
        data=text,
    )


def parse_image_file(content: bytes, filename: str) -> ParsedContent:
    """
    Parse image files (.png, .jpg, .jpeg, .webp).
    Returns base64-encoded content for Bedrock multimodal support.
    """
    # Determine MIME type from filename
    ext = Path(filename).suffix.lower()
    mime_types = {
        ".png": "image/png",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".webp": "image/webp",
        ".gif": "image/gif",
    }
    mime_type = mime_types.get(ext, "image/jpeg")
    
    # Encode to base64 for Bedrock
    encoded = base64.b64encode(content).decode()
    
    return ParsedContent(
        content_type="image",
        mime_type=mime_type,
        data=encoded,
        filename=filename,
        metadata={
            "size_bytes": len(content),
            "format": ext.lstrip(".").upper(),
        },
    )


def parse_pdf_file(content: bytes, filename: str = "document.pdf") -> ParsedContent:
    """
    Parse PDF files. Attempts extraction as:
    1. Native Bedrock document block (base64 PDF)
    2. Extracted text if multimodal is not available
    Returns both options in metadata.
    """
    # Store raw PDF for Bedrock document block
    encoded_pdf = base64.b64encode(content).decode()
    
    # Also attempt text extraction as fallback
    extracted_text = ""
    try:
        pdf_reader = PdfReader(io.BytesIO(content))
        pages = []
        for page_num, page in enumerate(pdf_reader.pages, 1):
            text = page.extract_text()
            if text:
                pages.append(f"--- Page {page_num} ---\n{text}")
        extracted_text = "\n\n".join(pages)
    except Exception as e:
        extracted_text = f"[PDF extraction failed: {str(e)}]"
    
    return ParsedContent(
        content_type="document_block",
        mime_type="application/pdf",
        data=encoded_pdf,
        filename=filename,
        metadata={
            "size_bytes": len(content),
            "fallback_text": extracted_text[:5000],  # First 5000 chars as fallback
            "extraction_format": "pdf",
        },
    )


def parse_excel_file(content: bytes, filename: str) -> ParsedContent:
    """
    Parse Excel (.xlsx, .xls) and CSV files.
    Converts to clean Markdown tables while preserving numeric accuracy.
    """
    ext = Path(filename).suffix.lower()
    
    try:
        if ext in [".xlsx", ".xls"]:
            # Read Excel with all sheets
            excel_file = io.BytesIO(content)
            xls = pd.ExcelFile(excel_file)
            
            markdown_tables = []
            for sheet_name in xls.sheet_names:
                df = pd.read_excel(excel_file, sheet_name=sheet_name)
                markdown_tables.append(f"## {sheet_name}\n\n{df.to_markdown(index=False)}")
            
            text = "\n\n".join(markdown_tables)
        elif ext == ".csv":
            # Read CSV
            csv_file = io.BytesIO(content)
            df = pd.read_csv(csv_file)
            text = df.to_markdown(index=False)
        else:
            text = "[Unsupported spreadsheet format]"
        
        return ParsedContent(
            content_type="text",
            mime_type="text/markdown",
            data=text or "[Empty spreadsheet]",
            filename=filename,
            metadata={
                "extraction_format": "spreadsheet",
                "file_type": ext.lstrip("."),
            },
        )
    except Exception as e:
        return ParsedContent(
            content_type="text",
            mime_type="text/plain",
            data=f"[Failed to parse spreadsheet: {str(e)}]",
            filename=filename,
            metadata={"error": str(e)},
        )


def parse_docx_file(content: bytes, filename: str = "document.docx") -> ParsedContent:
    """
    Parse Word documents (.docx) into structured Markdown.
    Preserves headings, bullet lists, tables, and formatting.
    """
    try:
        doc = Document(io.BytesIO(content))
        
        markdown_parts = []
        for para in doc.paragraphs:
            if para.text.strip():
                # Detect heading levels from style
                style_name = para.style.name
                if "Heading 1" in style_name:
                    markdown_parts.append(f"# {para.text}")
                elif "Heading 2" in style_name:
                    markdown_parts.append(f"## {para.text}")
                elif "Heading 3" in style_name:
                    markdown_parts.append(f"### {para.text}")
                elif "List" in style_name:
                    markdown_parts.append(f"- {para.text}")
                else:
                    markdown_parts.append(para.text)
        
        # Extract tables
        for table in doc.tables:
            markdown_table = []
            for i, row in enumerate(table.rows):
                cells = [cell.text.strip() for cell in row.cells]
                markdown_table.append("| " + " | ".join(cells) + " |")
                if i == 0:
                    # Add separator after header
                    markdown_table.append("|" + "|".join([" --- "] * len(cells)) + "|")
            
            if markdown_table:
                markdown_parts.append("\n".join(markdown_table))
        
        text = "\n\n".join(markdown_parts)
        
        return ParsedContent(
            content_type="text",
            mime_type="text/markdown",
            data=text or "[Empty document]",
            filename=filename,
            metadata={
                "extraction_format": "docx",
                "paragraphs": len(doc.paragraphs),
                "tables": len(doc.tables),
            },
        )
    except Exception as e:
        return ParsedContent(
            content_type="text",
            mime_type="text/plain",
            data=f"[Failed to parse DOCX: {str(e)}]",
            filename=filename,
            metadata={"error": str(e)},
        )


def parse_file(content: bytes, filename: str) -> ParsedContent:
    """
    Main entry point: automatically detects file type and routes to appropriate parser.
    """
    ext = Path(filename).suffix.lower()
    
    # Text files
    if ext in [".txt", ".md"]:
        return parse_text_file(content)
    
    # Image files
    elif ext in [".png", ".jpg", ".jpeg", ".webp", ".gif"]:
        return parse_image_file(content, filename)
    
    # PDF files
    elif ext == ".pdf":
        return parse_pdf_file(content, filename)
    
    # Spreadsheets
    elif ext in [".xlsx", ".xls", ".csv"]:
        return parse_excel_file(content, filename)
    
    # Word documents
    elif ext == ".docx":
        return parse_docx_file(content, filename)
    
    # Fallback: treat as text
    else:
        try:
            text = content.decode("utf-8", errors="replace")
            return ParsedContent(
                content_type="text",
                mime_type="text/plain",
                data=text,
                filename=filename,
            )
        except Exception as e:
            return ParsedContent(
                content_type="text",
                mime_type="text/plain",
                data=f"[Unsupported file type: {ext}]",
                filename=filename,
                metadata={"error": str(e)},
            )


def build_bedrock_content_block(parsed: ParsedContent) -> dict:
    """
    Convert ParsedContent to Bedrock Converse API content block format.
    Supports text, images, and document blocks.
    """
    if parsed.content_type == "text":
        return {
            "type": "text",
            "text": parsed.data,
        }
    elif parsed.content_type == "image":
        return {
            "type": "image",
            "source": {
                "type": "base64",
                "media_type": parsed.mime_type,
                "data": parsed.data,
            },
        }
    elif parsed.content_type == "document_block":
        return {
            "type": "document",
            "source": {
                "type": "base64",
                "media_type": parsed.mime_type,
                "data": parsed.data,
            },
        }
    else:
        # Fallback to text
        return {
            "type": "text",
            "text": str(parsed.data),
        }

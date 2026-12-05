/**
 * Clipboard utilities for Markdown to HTML conversion and dual-format copy.
 * Supports copying both rich HTML and plain text to clipboard for Gmail compatibility.
 */

/**
 * Convert Markdown to basic HTML
 * Supports: headings, bold, italic, lists, links, code blocks, tables
 */
export function markdownToHtml(markdown) {
  let html = markdown

  // Escape HTML entities first
  html = html
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')

  // Headers (h1-h6)
  html = html.replace(/^### (.*?)$/gm, '<h3>$1</h3>')
  html = html.replace(/^## (.*?)$/gm, '<h2>$1</h2>')
  html = html.replace(/^# (.*?)$/gm, '<h1>$1</h1>')

  // Bold
  html = html.replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>')
  html = html.replace(/__(.+?)__/g, '<strong>$1</strong>')

  // Italic
  html = html.replace(/\*(.*?)\*/g, '<em>$1</em>')
  html = html.replace(/_(.+?)_/g, '<em>$1</em>')

  // Inline code
  html = html.replace(/`([^`]+)`/g, '<code style="background:#f0f0f0;padding:2px 4px;font-family:monospace;">$1</code>')

  // Code blocks
  html = html.replace(/```[\s\S]*?```/g, (match) => {
    const code = match.replace(/```/g, '').trim()
    return `<pre style="background:#f5f5f5;padding:10px;overflow-x:auto;"><code>${code}</code></pre>`
  })

  // Unordered lists
  html = html.replace(/^\* (.*?)$/gm, '<li>$1</li>')
  html = html.replace(/^\- (.*?)$/gm, '<li>$1</li>')
  html = html.replace(/(<li>.*?<\/li>)/s, (match) => `<ul>${match}</ul>`)

  // Ordered lists
  html = html.replace(/^\d+\. (.*?)$/gm, '<li>$1</li>')

  // Links
  html = html.replace(/\[(.*?)\]\((.*?)\)/g, '<a href="$2">$1</a>')

  // Line breaks
  html = html.replace(/\n\n/g, '</p><p>')
  html = `<p>${html}</p>`

  // Tables (basic support for GitHub Flavored Markdown)
  html = html.replace(
    /\|(.+)\|\n\|[\s\-|:]+\|\n((?:\|.+\|\n?)*)/g,
    (match) => {
      const rows = match.split('\n').filter((row) => row.trim())
      const tableHtml = rows
        .map((row) => {
          const cells = row
            .split('|')
            .filter((cell) => cell.trim())
            .map((cell) => `<td style="padding:8px;border:1px solid #ddd;">${cell.trim()}</td>`)
            .join('')
          return rows.indexOf(row) === 0
            ? `<tr style="background:#f9f9f9;">${cells}</tr>`
            : `<tr>${cells}</tr>`
        })
        .join('')
      return `<table style="border-collapse:collapse;width:100%;">${tableHtml}</table>`
    }
  )

  return html
}

/**
 * Copy content to clipboard in multiple formats for maximum compatibility
 * Supports both text/plain and text/html for rich text pasting into Gmail
 */
export async function copyToClipboard(text, options = {}) {
  const { asHtml = false, includeText = true } = options

  try {
    // Build clipboard data
    const clipboardData = {}

    if (asHtml && includeText) {
      // Convert markdown to HTML
      const html = markdownToHtml(text)
      clipboardData['text/html'] = html
      clipboardData['text/plain'] = text
    } else if (asHtml) {
      const html = markdownToHtml(text)
      clipboardData['text/html'] = html
    } else {
      clipboardData['text/plain'] = text
    }

    // Try modern Clipboard API first
    if (navigator.clipboard && navigator.clipboard.write) {
      const blob = new Blob([clipboardData['text/plain'] || ''], { type: 'text/plain' })
      const html = new Blob([clipboardData['text/html'] || ''], { type: 'text/html' })

      const data = [
        new ClipboardItem({
          'text/html': html,
          'text/plain': blob,
        }),
      ]

      await navigator.clipboard.write(data)
      return { success: true, method: 'modern' }
    } else if (navigator.clipboard && navigator.clipboard.writeText) {
      // Fallback: use writeText for plain text
      await navigator.clipboard.writeText(text)
      return { success: true, method: 'writeText' }
    } else {
      // Legacy fallback using textarea
      return legacyCopy(text)
    }
  } catch (err) {
    console.error('Clipboard API error:', err)
    return legacyCopy(text)
  }
}

/**
 * Legacy copy method using textarea (fallback for older browsers)
 */
function legacyCopy(text) {
  try {
    const textarea = document.createElement('textarea')
    textarea.value = text
    textarea.style.position = 'fixed'
    textarea.style.opacity = '0'
    document.body.appendChild(textarea)
    textarea.select()
    document.execCommand('copy')
    document.body.removeChild(textarea)
    return { success: true, method: 'legacy' }
  } catch (err) {
    console.error('Legacy copy failed:', err)
    return { success: false, error: err.message }
  }
}

/**
 * Copy formatted reply as HTML + plain text (for Gmail rich text pasting)
 */
export async function copyFormattedReply(markdownText) {
  return copyToClipboard(markdownText, { asHtml: true, includeText: true })
}

/**
 * Copy raw Markdown text
 */
export async function copyMarkdownText(markdownText) {
  return copyToClipboard(markdownText, { asHtml: false, includeText: true })
}

/**
 * Format file size for display
 */
export function formatFileSize(bytes) {
  if (bytes === 0) return '0 Bytes'
  const k = 1024
  const sizes = ['Bytes', 'KB', 'MB', 'GB']
  const i = Math.floor(Math.log(bytes) / Math.log(k))
  return Math.round((bytes / Math.pow(k, i)) * 100) / 100 + ' ' + sizes[i]
}

/**
 * Format timestamp for display
 */
export function formatTimestamp(isoString) {
  if (!isoString) return ''
  const date = new Date(isoString)
  return date.toLocaleString()
}

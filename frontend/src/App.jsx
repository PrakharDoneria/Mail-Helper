/**
 * App.jsx - Main Email Reply & Revision Agent Application
 * Mobile-first React PWA with chat interface, model selection, and copy functionality.
 */

import { useState, useEffect, useRef } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import {
  Send,
  Copy,
  FileUp,
  Menu,
  X,
  Loader,
  Check,
  AlertCircle,
  Book,
  Settings,
} from 'lucide-react'

import ModelSelector from './components/ModelSelector'
import SavedRulesDrawer from './components/SavedRulesDrawer'
import ThreadHistoryDrawer from './components/ThreadHistoryDrawer'
import {
  copyFormattedReply,
  copyMarkdownText,
  formatFileSize,
  formatTimestamp,
} from './utils/clipboard'

export default function App() {
  // State
  const [threadId, setThreadId] = useState(null)
  const [messages, setMessages] = useState([])
  const [currentDraft, setCurrentDraft] = useState('')
  const [userInput, setUserInput] = useState('')
  const [selectedModel, setSelectedModel] = useState('openai.gpt-6.2-sol')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [uploadedFiles, setUploadedFiles] = useState([])
  const [copiedText, setCopiedText] = useState('')
  const [showMenu, setShowMenu] = useState(false)
  const [showRulesDrawer, setShowRulesDrawer] = useState(false)
  const [showThreadHistory, setShowThreadHistory] = useState(false)
  const [localThreads, setLocalThreads] = useState([])
  const fileInputRef = useRef(null)
  const messagesEndRef = useRef(null)

  // Load threads from localStorage on mount
  useEffect(() => {
    loadThreadsFromStorage()
  }, [])

  // Auto-scroll to bottom when messages change
  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages, currentDraft])

  // Save thread to localStorage whenever it changes
  useEffect(() => {
    if (threadId) {
      saveThreadToStorage()
    }
  }, [threadId, messages, currentDraft])

  // Load threads from localStorage
  function loadThreadsFromStorage() {
    try {
      const stored = localStorage.getItem('emailThreads')
      if (stored) {
        setLocalThreads(JSON.parse(stored))
      }
    } catch (err) {
      console.error('Error loading threads:', err)
    }
  }

  // Save current thread to localStorage
  function saveThreadToStorage() {
    try {
      const thread = {
        threadId,
        title: currentDraft.substring(0, 50) || 'Untitled',
        originalEmail: messages[0]?.content || '',
        messages,
        currentDraft,
        updatedAt: new Date().toISOString(),
      }

      const stored = localStorage.getItem('emailThreads')
      let threads = stored ? JSON.parse(stored) : []
      threads = threads.filter((t) => t.threadId !== threadId)
      threads.push(thread)
      localStorage.setItem('emailThreads', JSON.stringify(threads))
      setLocalThreads(threads)
    } catch (err) {
      console.error('Error saving thread:', err)
    }
  }

  // Create new thread
  function newThread() {
    setThreadId(null)
    setMessages([])
    setCurrentDraft('')
    setUserInput('')
    setUploadedFiles([])
    setError(null)
  }

  // Load thread from history
  function selectThread(id) {
    const thread = localThreads.find((t) => t.threadId === id)
    if (thread) {
      setThreadId(thread.threadId)
      setMessages(thread.messages || [])
      setCurrentDraft(thread.currentDraft || '')
      setError(null)
    }
  }

  // Handle file upload
  async function handleFileUpload(e) {
    const files = Array.from(e.target.files || [])
    if (!files.length) return

    for (const file of files) {
      try {
        const formData = new FormData()
        formData.append('file', file)
        formData.append('thread_id', threadId || 'new')

        const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
        const response = await fetch(`${apiBase}/upload`, {
          method: 'POST',
          body: formData,
        })

        if (!response.ok) throw new Error('Upload failed')
        const data = await response.json()

        setUploadedFiles((prev) => [
          ...prev,
          {
            name: file.name,
            size: file.size,
            type: file.type,
            parsed: data.parsed,
          },
        ])

        setError(null)
      } catch (err) {
        console.error('Upload error:', err)
        setError(`Failed to upload ${file.name}`)
      }
    }

    if (fileInputRef.current) {
      fileInputRef.current.value = ''
    }
  }

  // Send message to API
  async function handleSendMessage() {
    if (!userInput.trim() && uploadedFiles.length === 0) return

    const currentThreadId = threadId || `thread-${Date.now()}`
    if (!threadId) {
      setThreadId(currentThreadId)
    }

    try {
      setLoading(true)
      setError(null)

      let messageContent = userInput
      if (uploadedFiles.length > 0) {
        messageContent += `\n\n[Attachments: ${uploadedFiles.map((f) => f.name).join(', ')}]`
      }

      const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
      const response = await fetch(`${apiBase}/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          thread_id: currentThreadId,
          user_message: messageContent,
          model_id: selectedModel,
        }),
      })

      if (!response.ok) {
        const errorData = await response.json()
        throw new Error(errorData.detail || 'Chat failed')
      }

      const data = await response.json()

      setMessages(
        data.messages.map((m) => ({
          role: m.role,
          content: m.content,
          model_id: m.model_id,
          timestamp: m.timestamp,
        }))
      )
      setCurrentDraft(data.draft)
      setUserInput('')
      setUploadedFiles([])
    } catch (err) {
      console.error('Chat error:', err)
      setError(err.message || 'Failed to send message')
    } finally {
      setLoading(false)
    }
  }

  // Copy formatted reply to clipboard
  async function handleCopyFormatted() {
    if (!currentDraft) return
    try {
      const result = await copyFormattedReply(currentDraft)
      if (result.success) {
        setCopiedText('formatted')
        setTimeout(() => setCopiedText(''), 2000)
      } else {
        setError('Failed to copy to clipboard')
      }
    } catch (err) {
      setError('Copy failed: ' + err.message)
    }
  }

  // Copy markdown to clipboard
  async function handleCopyMarkdown() {
    if (!currentDraft) return
    try {
      const result = await copyMarkdownText(currentDraft)
      if (result.success) {
        setCopiedText('markdown')
        setTimeout(() => setCopiedText(''), 2000)
      } else {
        setError('Failed to copy to clipboard')
      }
    } catch (err) {
      setError('Copy failed: ' + err.message)
    }
  }

  return (
    <div className="min-h-screen bg-gray-50 flex flex-col max-w-5xl mx-auto">
      {/* Header */}
      <header className="bg-white border-b border-gray-200 sticky top-0 z-30 shadow-sm">
        <div className="px-4 py-3 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <button
              onClick={() => setShowMenu(!showMenu)}
              className="btn-icon md:hidden"
            >
              {showMenu ? <X size={24} /> : <Menu size={24} />}
            </button>
            <h1 className="text-xl font-bold text-blue-600">Vivek's Email Assistant</h1>
          </div>

          <div className="flex items-center gap-2">
            <button
              onClick={() => setShowRulesDrawer(true)}
              className="btn-icon hidden sm:block"
              title="Saved Rules"
            >
              <Book size={20} />
            </button>
            <button
              onClick={() => setShowThreadHistory(true)}
              className="btn-icon hidden sm:block"
              title="Thread History"
            >
              <Settings size={20} />
            </button>
            <button
              onClick={newThread}
              className="btn-primary text-sm px-3 py-2"
            >
              New
            </button>
          </div>
        </div>

        {/* Mobile Menu */}
        {showMenu && (
          <div className="md:hidden border-t border-gray-200 bg-gray-50 p-4 space-y-2">
            <button
              onClick={() => {
                setShowRulesDrawer(true)
                setShowMenu(false)
              }}
              className="w-full text-left px-4 py-2 hover:bg-gray-200 rounded"
            >
              Saved Rules
            </button>
            <button
              onClick={() => {
                setShowThreadHistory(true)
                setShowMenu(false)
              }}
              className="w-full text-left px-4 py-2 hover:bg-gray-200 rounded"
            >
              Thread History
            </button>
          </div>
        )}
      </header>

      {/* Main Content */}
      <main className="flex-1 overflow-y-auto p-4 space-y-4">
        {/* Model Selector */}
        <div className="card p-4">
          <label className="block text-sm font-medium mb-2">AI Model</label>
          <ModelSelector
            selectedModel={selectedModel}
            onModelChange={setSelectedModel}
            disabled={loading}
          />
        </div>

        {/* Chat Messages */}
        <div className="space-y-4">
          {messages.map((msg, idx) => (
            <div
              key={idx}
              className={`card p-4 ${msg.role === 'user' ? 'bg-blue-50 border-blue-200' : 'bg-gray-50'}`}
            >
              <div className="text-xs font-semibold text-gray-600 mb-2 uppercase">
                {msg.role === 'user' ? 'You' : 'Assistant'}
                {msg.model_id && ` • ${msg.model_id}`}
              </div>
              {msg.role === 'user' ? (
                <p className="text-gray-900 whitespace-pre-wrap">{msg.content}</p>
              ) : (
                <div className="markdown-content text-gray-900">
                  <ReactMarkdown remarkPlugins={[remarkGfm]}>
                    {msg.content}
                  </ReactMarkdown>
                </div>
              )}
              {msg.timestamp && (
                <p className="text-xs text-gray-500 mt-2">{formatTimestamp(msg.timestamp)}</p>
              )}
            </div>
          ))}

          {/* Current Draft */}
          {currentDraft && !loading && (
            <div className="card p-4 border-green-200 bg-green-50">
              <div className="text-xs font-semibold text-gray-600 mb-2 uppercase">
                Current Draft
              </div>
              <div className="markdown-content text-gray-900 mb-4">
                <ReactMarkdown remarkPlugins={[remarkGfm]}>
                  {currentDraft}
                </ReactMarkdown>
              </div>

              {/* Copy Buttons */}
              <div className="flex gap-2">
                <button
                  onClick={handleCopyFormatted}
                  className={`flex-1 btn-primary flex items-center justify-center gap-2 text-sm transition-all ${
                    copiedText === 'formatted' ? 'bg-green-600' : ''
                  }`}
                >
                  {copiedText === 'formatted' ? (
                    <>
                      <Check size={18} />
                      Copied!
                    </>
                  ) : (
                    <>
                      <Copy size={18} />
                      Copy Formatted
                    </>
                  )}
                </button>
                <button
                  onClick={handleCopyMarkdown}
                  className={`flex-1 btn-secondary flex items-center justify-center gap-2 text-sm transition-all ${
                    copiedText === 'markdown' ? 'bg-gray-400 text-white' : ''
                  }`}
                >
                  {copiedText === 'markdown' ? (
                    <>
                      <Check size={18} />
                      Copied!
                    </>
                  ) : (
                    <>
                      <Copy size={18} />
                      Copy Markdown
                    </>
                  )}
                </button>
              </div>
            </div>
          )}

          {/* Loading State */}
          {loading && (
            <div className="card p-4 flex items-center justify-center gap-2 text-gray-600">
              <Loader size={20} className="animate-spin" />
              <span>Generating reply...</span>
            </div>
          )}

          {/* Error State */}
          {error && (
            <div className="card p-4 bg-red-50 border-red-200 flex items-start gap-3">
              <AlertCircle size={20} className="text-red-600 flex-shrink-0 mt-0.5" />
              <div>
                <p className="font-semibold text-red-800">Error</p>
                <p className="text-sm text-red-700">{error}</p>
              </div>
            </div>
          )}
        </div>

        {/* Uploaded Files */}
        {uploadedFiles.length > 0 && (
          <div className="card p-4 bg-purple-50 border-purple-200">
            <h3 className="font-semibold text-sm mb-2">Attached Files</h3>
            <div className="space-y-2">
              {uploadedFiles.map((file, idx) => (
                <div key={idx} className="flex items-center justify-between gap-2 p-2 bg-white rounded border border-purple-200">
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium truncate">{file.name}</p>
                    <p className="text-xs text-gray-600">{formatFileSize(file.size)}</p>
                  </div>
                  <button
                    onClick={() => setUploadedFiles((prev) => prev.filter((_, i) => i !== idx))}
                    className="btn-icon text-red-600 hover:bg-red-50 flex-shrink-0"
                  >
                    <X size={18} />
                  </button>
                </div>
              ))}
            </div>
          </div>
        )}

        <div ref={messagesEndRef} />
      </main>

      {/* Input Area */}
      <footer className="bg-white border-t border-gray-200 p-4 sticky bottom-0">
        <div className="space-y-3">
          <div>
            <input
              ref={fileInputRef}
              type="file"
              multiple
              onChange={handleFileUpload}
              className="hidden"
              accept=".txt,.pdf,.png,.jpg,.jpeg,.webp,.xlsx,.xls,.csv,.docx"
            />
            <button
              onClick={() => fileInputRef.current?.click()}
              disabled={loading}
              className="btn-secondary w-full flex items-center justify-center gap-2 text-sm"
            >
              <FileUp size={18} />
              Attach Files (Optional)
            </button>
          </div>

          <div className="flex gap-2">
            <textarea
              value={userInput}
              onChange={(e) => setUserInput(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && e.ctrlKey) {
                  handleSendMessage()
                }
              }}
              placeholder="Paste email or type your request... (Ctrl+Enter to send)"
              className="input-field resize-none flex-1 max-h-24"
              rows="3"
            />
            <button
              onClick={handleSendMessage}
              disabled={loading || (!userInput.trim() && uploadedFiles.length === 0)}
              className="btn-primary flex items-center justify-center gap-2 flex-shrink-0"
            >
              {loading ? (
                <Loader size={20} className="animate-spin" />
              ) : (
                <Send size={20} />
              )}
            </button>
          </div>
        </div>
      </footer>

      {/* Drawers */}
      <SavedRulesDrawer
        isOpen={showRulesDrawer}
        onClose={() => setShowRulesDrawer(false)}
      />
      <ThreadHistoryDrawer
        isOpen={showThreadHistory}
        onClose={() => setShowThreadHistory(false)}
        currentThreadId={threadId}
        onSelectThread={selectThread}
        threads={localThreads}
      />
    </div>
  )
}

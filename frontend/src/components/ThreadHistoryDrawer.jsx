/**
 * ThreadHistoryDrawer Component
 * Displays thread history and allows switching between sessions.
 */

import { useState, useEffect } from 'react'
import { X, MessageCircle, Trash2 } from 'lucide-react'

export default function ThreadHistoryDrawer({ isOpen, onClose, currentThreadId, onSelectThread, threads = [] }) {
  const [localThreads, setLocalThreads] = useState([])

  // Load threads from localStorage on mount
  useEffect(() => {
    if (isOpen) {
      loadThreadsFromStorage()
    }
  }, [isOpen])

  function loadThreadsFromStorage() {
    try {
      const stored = localStorage.getItem('emailThreads')
      if (stored) {
        const parsed = JSON.parse(stored)
        // Sort by most recent first
        const sorted = parsed.sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt))
        setLocalThreads(sorted)
      }
    } catch (err) {
      console.error('Error loading threads from storage:', err)
    }
  }

  function handleSelectThread(threadId) {
    onSelectThread(threadId)
    onClose()
  }

  function handleDeleteThread(threadId, e) {
    e.stopPropagation()
    if (!confirm('Delete this thread?')) return

    try {
      const stored = localStorage.getItem('emailThreads')
      if (stored) {
        const parsed = JSON.parse(stored)
        const filtered = parsed.filter((t) => t.threadId !== threadId)
        localStorage.setItem('emailThreads', JSON.stringify(filtered))
        setLocalThreads(filtered)
      }
    } catch (err) {
      console.error('Error deleting thread:', err)
    }
  }

  if (!isOpen) return null

  return (
    <>
      {/* Overlay */}
      <div
        className="fixed inset-0 bg-black bg-opacity-30 z-40"
        onClick={onClose}
      />

      {/* Drawer */}
      <div className="fixed left-0 top-0 h-full w-80 max-w-full bg-white shadow-lg z-50 overflow-y-auto flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-gray-200 sticky top-0 bg-white">
          <h2 className="text-xl font-semibold">Thread History</h2>
          <button
            onClick={onClose}
            className="btn-icon"
          >
            <X size={24} />
          </button>
        </div>

        {/* Content */}
        <div className="flex-1 overflow-y-auto p-4">
          {localThreads.length === 0 ? (
            <div className="text-center py-8 text-gray-600">
              <MessageCircle size={40} className="mx-auto mb-2 text-gray-400" />
              <p>No threads yet.</p>
              <p className="text-sm mt-2">Your email threads will appear here.</p>
            </div>
          ) : (
            <div className="space-y-2">
              {localThreads.map((thread) => (
                <button
                  key={thread.threadId}
                  onClick={() => handleSelectThread(thread.threadId)}
                  className={`w-full text-left card p-3 hover:bg-blue-50 transition-colors ${
                    currentThreadId === thread.threadId ? 'bg-blue-100 border-blue-300' : ''
                  }`}
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="flex-1 min-w-0">
                      <h3 className="font-semibold text-sm truncate">
                        {thread.title || 'Untitled'}
                      </h3>
                      {thread.originalEmail && (
                        <p className="text-xs text-gray-600 line-clamp-2 mt-1">
                          {thread.originalEmail.substring(0, 100)}...
                        </p>
                      )}
                      <p className="text-xs text-gray-500 mt-2">
                        {new Date(thread.updatedAt).toLocaleDateString()} {new Date(thread.updatedAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                      </p>
                      {thread.messages && thread.messages.length > 0 && (
                        <p className="text-xs text-blue-600 mt-1">
                          {thread.messages.length} message{thread.messages.length !== 1 ? 's' : ''}
                        </p>
                      )}
                    </div>
                    <button
                      onClick={(e) => handleDeleteThread(thread.threadId, e)}
                      className="btn-icon text-red-600 hover:bg-red-50 flex-shrink-0"
                    >
                      <Trash2 size={18} />
                    </button>
                  </div>
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Footer */}
        <div className="p-4 border-t border-gray-200 bg-gray-50">
          <p className="text-xs text-gray-600 text-center">
            {localThreads.length} thread{localThreads.length !== 1 ? 's' : ''} total
          </p>
        </div>
      </div>
    </>
  )
}

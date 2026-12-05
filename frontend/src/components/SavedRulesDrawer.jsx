/**
 * SavedRulesDrawer Component
 * Displays, adds, and manages persistent user preferences (standing rules).
 */

import { useState, useEffect } from 'react'
import { X, Plus, Trash2 } from 'lucide-react'

export default function SavedRulesDrawer({ isOpen, onClose, userId = 'default_father_profile' }) {
  const [rules, setRules] = useState([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(null)
  const [showForm, setShowForm] = useState(false)
  const [newRule, setNewRule] = useState({ ruleText: '', category: 'general' })
  const [submitting, setSubmitting] = useState(false)

  // Load rules when drawer opens
  useEffect(() => {
    if (isOpen) {
      fetchRules()
    }
  }, [isOpen])

  async function fetchRules() {
    try {
      setLoading(true)
      const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
      const response = await fetch(`${apiBase}/preferences?user_id=${userId}`)
      if (!response.ok) throw new Error('Failed to fetch preferences')
      const data = await response.json()
      setRules(data.rules || [])
      setError(null)
    } catch (err) {
      console.error('Error fetching rules:', err)
      setError('Failed to load rules')
    } finally {
      setLoading(false)
    }
  }

  async function handleAddRule() {
    if (!newRule.ruleText.trim()) {
      alert('Please enter a rule')
      return
    }

    try {
      setSubmitting(true)
      const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
      const response = await fetch(`${apiBase}/preferences`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          rule_text: newRule.ruleText,
          category: newRule.category,
          user_id: userId,
        }),
      })

      if (!response.ok) throw new Error('Failed to save rule')
      await fetchRules()
      setNewRule({ ruleText: '', category: 'general' })
      setShowForm(false)
    } catch (err) {
      console.error('Error saving rule:', err)
      alert('Failed to save rule')
    } finally {
      setSubmitting(false)
    }
  }

  async function handleDeleteRule(ruleId) {
    if (!confirm('Delete this rule?')) return

    try {
      const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
      const response = await fetch(`${apiBase}/preferences/${ruleId}?user_id=${userId}`, {
        method: 'DELETE',
      })

      if (!response.ok) throw new Error('Failed to delete rule')
      await fetchRules()
    } catch (err) {
      console.error('Error deleting rule:', err)
      alert('Failed to delete rule')
    }
  }

  if (!isOpen) return null

  const categoryColors = {
    tone: 'bg-blue-100 text-blue-800',
    signoff: 'bg-green-100 text-green-800',
    formatting: 'bg-purple-100 text-purple-800',
    policy: 'bg-red-100 text-red-800',
    general: 'bg-gray-100 text-gray-800',
  }

  return (
    <>
      {/* Overlay */}
      <div
        className="fixed inset-0 bg-black bg-opacity-30 z-40"
        onClick={onClose}
      />

      {/* Drawer */}
      <div className="fixed right-0 top-0 h-full w-96 max-w-full bg-white shadow-lg z-50 overflow-y-auto flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-gray-200 sticky top-0 bg-white">
          <h2 className="text-xl font-semibold">Saved Rules</h2>
          <button
            onClick={onClose}
            className="btn-icon"
          >
            <X size={24} />
          </button>
        </div>

        {/* Content */}
        <div className="flex-1 overflow-y-auto p-4">
          {loading ? (
            <div className="text-center py-8 text-gray-600">Loading rules...</div>
          ) : error ? (
            <div className="text-center py-8 text-red-600">{error}</div>
          ) : rules.length === 0 ? (
            <div className="text-center py-8 text-gray-600">
              <p>No standing rules yet.</p>
              <p className="text-sm mt-2">Rules help maintain consistent tone and formatting across all emails.</p>
            </div>
          ) : (
            <div className="space-y-3">
              {rules.map((rule) => (
                <div
                  key={rule.ruleId}
                  className="card p-3"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div className="flex-1">
                      <span className={`inline-block text-xs font-semibold px-2 py-1 rounded mb-2 ${categoryColors[rule.category] || categoryColors.general}`}>
                        {rule.category}
                      </span>
                      <p className="text-sm text-gray-800">{rule.ruleText}</p>
                      <p className="text-xs text-gray-500 mt-2">
                        {new Date(rule.createdAt).toLocaleDateString()}
                      </p>
                    </div>
                    <button
                      onClick={() => handleDeleteRule(rule.ruleId)}
                      className="btn-icon text-red-600 hover:bg-red-50"
                    >
                      <Trash2 size={18} />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          {/* Add Rule Form */}
          {showForm && (
            <div className="mt-4 card p-4 bg-blue-50 border-blue-200">
              <h3 className="font-semibold text-sm mb-3">Add New Rule</h3>
              <div className="space-y-3">
                <div>
                  <label className="block text-sm font-medium mb-1">Rule</label>
                  <textarea
                    value={newRule.ruleText}
                    onChange={(e) => setNewRule({ ...newRule, ruleText: e.target.value })}
                    placeholder="e.g., Always sign off with 'Best regards, [Name]'"
                    className="input-field min-h-20 resize-none"
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium mb-1">Category</label>
                  <select
                    value={newRule.category}
                    onChange={(e) => setNewRule({ ...newRule, category: e.target.value })}
                    className="input-field"
                  >
                    <option value="tone">Tone</option>
                    <option value="signoff">Sign-off</option>
                    <option value="formatting">Formatting</option>
                    <option value="policy">Policy</option>
                    <option value="general">General</option>
                  </select>
                </div>
                <div className="flex gap-2">
                  <button
                    onClick={handleAddRule}
                    disabled={submitting}
                    className="btn-primary flex-1"
                  >
                    {submitting ? 'Saving...' : 'Save Rule'}
                  </button>
                  <button
                    onClick={() => setShowForm(false)}
                    className="btn-secondary flex-1"
                  >
                    Cancel
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>

        {/* Footer */}
        {!showForm && (
          <div className="p-4 border-t border-gray-200 bg-gray-50">
            <button
              onClick={() => setShowForm(true)}
              className="btn-primary w-full flex items-center justify-center gap-2"
            >
              <Plus size={20} />
              Add New Rule
            </button>
          </div>
        )}
      </div>
    </>
  )
}

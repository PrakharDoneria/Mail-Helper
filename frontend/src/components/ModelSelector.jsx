/**
 * ModelSelector Component
 * Displays all 21 Bedrock models organized by tier with OpenAI prioritized at top.
 */

import { useState, useEffect } from 'react'
import { ChevronDown } from 'lucide-react'

export default function ModelSelector({ selectedModel, onModelChange, disabled = false }) {
  const [isOpen, setIsOpen] = useState(false)
  const [models, setModels] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  // Fetch models from API
  useEffect(() => {
    fetchModels()
  }, [])

  async function fetchModels() {
    try {
      setLoading(true)
      const apiBase = import.meta.env.VITE_API_BASE_URL || 'http://localhost:8000'
      const response = await fetch(`${apiBase}/models`)
      if (!response.ok) throw new Error('Failed to fetch models')
      const data = await response.json()
      
      // Sort models: OpenAI first, then by tier order
      const sorted = data.models.sort((a, b) => {
        if (a.provider === 'OpenAI' && b.provider !== 'OpenAI') return -1
        if (a.provider !== 'OpenAI' && b.provider === 'OpenAI') return 1
        return a.tier_order - b.tier_order
      })
      
      setModels(sorted)
      setError(null)
    } catch (err) {
      console.error('Error fetching models:', err)
      setError('Failed to load models')
    } finally {
      setLoading(false)
    }
  }

  // Find selected model info
  const selectedModelInfo = models.find((m) => m.model_id === selectedModel)
  const displayName = selectedModelInfo?.display_name || 'Select a model'

  // Group models by provider
  const groupedModels = models.reduce((acc, model) => {
    if (!acc[model.provider]) {
      acc[model.provider] = []
    }
    acc[model.provider].push(model)
    return acc
  }, {})

  // Priority: OpenAI, then others
  const orderedProviders = [
    'OpenAI',
    'Anthropic',
    'Amazon',
    'Google',
    'DeepSeek',
  ].filter((p) => groupedModels[p])

  return (
    <div className="relative">
      <button
        onClick={() => setIsOpen(!isOpen)}
        disabled={disabled || loading || error}
        className="btn-secondary w-full text-left flex items-center justify-between gap-2"
      >
        <div className="flex-1 min-w-0">
          <div className="text-sm font-medium truncate">{displayName}</div>
          {selectedModelInfo && (
            <div className="text-xs text-gray-600">
              ${selectedModelInfo.pricing_input_per_1m.toFixed(2)} in / ${selectedModelInfo.pricing_output_per_1m.toFixed(2)} out per 1M tokens
            </div>
          )}
        </div>
        <ChevronDown size={20} className={`transition-transform ${isOpen ? 'rotate-180' : ''}`} />
      </button>

      {isOpen && (
        <div className="absolute top-full left-0 right-0 mt-2 bg-white border border-gray-300 rounded-lg shadow-lg z-50 max-h-96 overflow-y-auto">
          {loading ? (
            <div className="p-4 text-center text-gray-600">Loading models...</div>
          ) : error ? (
            <div className="p-4 text-center text-red-600">{error}</div>
          ) : (
            orderedProviders.map((provider) => (
              <div key={provider}>
                <div className="px-4 py-2 bg-gray-100 font-semibold text-sm text-gray-700 sticky top-0">
                  {provider}
                </div>
                {groupedModels[provider].map((model) => (
                  <button
                    key={model.model_id}
                    onClick={() => {
                      onModelChange(model.model_id)
                      setIsOpen(false)
                    }}
                    className={`w-full px-4 py-3 text-left border-b last:border-b-0 hover:bg-blue-50 transition-colors ${
                      selectedModel === model.model_id ? 'bg-blue-100' : ''
                    }`}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <div className="flex-1 min-w-0">
                        <div className="font-medium text-sm">{model.display_name}</div>
                        <div className="text-xs text-gray-600">{model.tier_name}</div>
                        <div className="text-xs text-gray-700 line-clamp-2">{model.use_case}</div>
                        <div className="text-xs text-gray-500 mt-1">
                          ${model.pricing_input_per_1m.toFixed(2)} / ${model.pricing_output_per_1m.toFixed(2)}
                        </div>
                      </div>
                      {model.multimodal && (
                        <span className="text-xs bg-purple-200 text-purple-800 px-2 py-1 rounded whitespace-nowrap">
                          Multimodal
                        </span>
                      )}
                      {model.reasoning_capable && (
                        <span className="text-xs bg-green-200 text-green-800 px-2 py-1 rounded whitespace-nowrap">
                          Reasoning
                        </span>
                      )}
                    </div>
                  </button>
                ))}
              </div>
            ))
          )}
        </div>
      )}
    </div>
  )
}

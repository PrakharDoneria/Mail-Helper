// Service Worker for offline support and caching

const CACHE_NAME = 'email-reply-agent-v1'
const URLS_TO_CACHE = [
  '/',
  '/index.html',
  '/manifest.json',
]

// Install event: cache essential files
self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(cache => {
      return cache.addAll(URLS_TO_CACHE).catch(err => {
        console.log('Cache.addAll error:', err)
        return Promise.resolve()
      })
    })
  )
  self.skipWaiting()
})

// Activate event: clean up old caches
self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys().then(cacheNames => {
      return Promise.all(
        cacheNames.map(cacheName => {
          if (cacheName !== CACHE_NAME) {
            return caches.delete(cacheName)
          }
        })
      )
    })
  )
  self.clients.claim()
})

// Fetch event: network-first strategy for API calls, cache-first for static assets
self.addEventListener('fetch', event => {
  const { request } = event

  // Skip API calls to Lambda Function URL (network only)
  if (request.url.includes('/api/') || request.url.includes('lambda-url')) {
    return
  }

  // For static assets, use cache-first strategy
  event.respondWith(
    caches.match(request).then(response => {
      return (
        response ||
        fetch(request).then(response => {
          // Don't cache non-GET requests or responses with errors
          if (request.method !== 'GET' || response.status >= 400) {
            return response
          }
          return caches.open(CACHE_NAME).then(cache => {
            cache.put(request, response.clone())
            return response
          })
        })
      )
    })
  )
})

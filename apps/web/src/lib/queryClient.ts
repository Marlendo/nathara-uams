import { QueryClient } from '@tanstack/react-query'

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 1000 * 60,
      // Try the request even with no signal: the service worker may be able to answer from what it kept.
      networkMode: 'offlineFirst',
      retry: (failureCount, error: unknown) => {
        const response = (error as { response?: { status: number; data?: { error?: { code?: string } } } })?.response
        const status = response?.status
        const code = response?.data?.error?.code
        // 429 jujur: jangan retry otomatis (perlu jeda/Tombol Cari), sisanya <=2x backoff.
        if (status === 401 || status === 403 || status === 404 || status === 429 || code === 'RATE_LIMITED') return false
        return failureCount < 2
      },
      retryDelay: (attempt) => Math.min(1000 * 2 ** attempt, 8000),
    },
    mutations: {
      retry: false,
    },
  },
})

import axios, { AxiosError, InternalAxiosRequestConfig } from 'axios'
import { toast } from 'sonner'
import { clearApiCache } from '@/lib/apiCache'
import { t } from '@/i18n'

export const apiClient = axios.create({
  baseURL: import.meta.env.VITE_API_URL || '/api/v1',
  headers: { 'Content-Type': 'application/json' },
  // Cookie sesi httpOnly "uams-sso" ikut terkirim (satu domain, SameSite=Lax).
  withCredentials: true,
})

apiClient.interceptors.request.use((config: InternalAxiosRequestConfig) => config)

apiClient.interceptors.response.use(
  (response) => response,
  (error: AxiosError) => {
    const status = error.response?.status
    const endpoint = error.config?.url ?? ''
    // CallbackPage yang memetakan 401/403 untuk /sso/session — jangan doble arah.
    const handledByCallback = endpoint.includes('/sso/session')

    if (status === 429) {
      const body = error.response?.data as { error?: { retry_after?: unknown } } | undefined
      const raw = error.response?.headers?.['retry-after'] ?? body?.error?.retry_after
      const seconds = Number(raw)
      toast.error(t('common.rate_limited') + (Number.isFinite(seconds) && seconds > 0 ? ` · ${Math.ceil(seconds)}s` : ''))
    } else if (status != null && status >= 500) {
      toast.error('Server error. Please try again later.')
    } else if (!handledByCallback && status === 401 && !window.location.pathname.startsWith('/login')) {
      // Sesi SSO habis/tidak valid: 401 -> sso-failed (cookie httpOnly, tanpa token JS).
      clearApiCache()
      window.location.href = '/login?error=sso_failed'
    } else if (!handledByCallback && status === 403 && !window.location.pathname.startsWith('/403')) {
      window.location.href = '/403'
    }
    return Promise.reject(error)
  },
)

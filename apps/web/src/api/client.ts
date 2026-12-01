import axios, { AxiosError, InternalAxiosRequestConfig } from 'axios'
import { toast } from 'sonner'
import { clearApiCache } from '@/lib/apiCache'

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
    if (error.response?.status === 429) {
      toast.error('Rate limit exceeded. Please slow down.')
    } else if (error.response && error.response.status >= 500) {
      toast.error('Server error. Please try again later.')
    } else if (error.response?.status === 401 && !window.location.pathname.startsWith('/login')) {
      // Sesi SSO habis/tidak valid: kembali ke pintu SSO (tanpa simpan token di JS).
      clearApiCache()
      window.location.href = '/login'
    }
    return Promise.reject(error)
  },
)

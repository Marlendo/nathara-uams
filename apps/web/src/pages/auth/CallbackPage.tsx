import { useEffect, useRef } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { Loader2 } from 'lucide-react'
import { authApi, safeNext } from '@/api'
import { useAuthStore } from '@/stores/authStore'

/**
 * /auth/callback — NOL input. Terima ?code&state dari IdP lalu tukar di BFF
 * lewat {code, state}. Refresh token TIDAK pernah masuk browser; query dibuang
 * dengan navigate(replace). Nilai code/state TIDAK dicatat/log/tampilkan.
 * Penukaran di BFF via EDGE sso-token; gagal = fail-closed jujur, bukan loop.
 * 401 -> /login?error=sso_failed, 403 -> /403 (konsisten dengan interceptor).
 */
export function CallbackPage() {
  const [params] = useSearchParams()
  const navigate = useNavigate()
  const { setAuth } = useAuthStore()
  const started = useRef(false)

  useEffect(() => {
    if (started.current) return
    started.current = true

    const error = params.get('error')
    const code = params.get('code')
    const state = params.get('state')

    if (error || !code || !state) {
      navigate(
        error === 'access_denied' ? '/login?error=access_denied' : '/login?error=missing_code',
        { replace: true },
      )
      return
    }

    let cancelled = false
    authApi
      .createSession(code, state)
      .then((result) => authApi.me().then((user) => ({ user, next: result.next })))
      .then(({ user, next }) => {
        if (cancelled) return
        setAuth(user)
        // next dari BFF (sudah lewat safeNext BE) dicek ulang di FE defense-in-depth.
        navigate(safeNext(next) ?? safeNext(params.get('next')) ?? '/dashboard', { replace: true })
      })
      .catch((err: { response?: { status?: number } }) => {
        if (cancelled) return
        const status = err?.response?.status
        if (status === 403) {
          navigate('/403', { replace: true })
          return
        }
        navigate(status === 401 ? '/login?error=sso_failed' : '/login?error=sso_exchange_failed', { replace: true })
      })

    return () => { cancelled = true }
  }, [params, navigate, setAuth])

  return (
    <main className="flex min-h-screen items-center justify-center bg-gray-50 dark:bg-gray-900">
      <div className="flex flex-col items-center gap-3 text-gray-600 dark:text-gray-300">
        <Loader2 className="h-6 w-6 animate-spin" />
        <p className="text-sm">Memproses masuk dengan SSO Nathara…</p>
      </div>
    </main>
  )
}

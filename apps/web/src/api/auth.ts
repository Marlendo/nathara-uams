import { apiClient } from './client'
import type { InvitationDetails, User } from '@/types'

/**
 * SSO pusat Nathara (PKCE berkonteks S256). Tidak ada password/token Bearer di
 * JS: sesi = cookie httpOnly "uams-sso" (SameSite=Lax), dikirim otomatis
 * browser karena API base relatif satu domain.
 */

/** safeNext tegas (D-PKCE-3, sinkron BE): HANYA "/app" exact atau prefix "/app/". */
export function safeNext(next?: string | null): string | undefined {
  if (!next) return undefined
  const value = next.trim()
  if (value !== '/app' && !value.startsWith('/app/')) return undefined
  if (value.startsWith('//') || value.includes('\\') || value.includes('://')) return undefined
  if (/^\/[a-z]+:/i.test(value)) return undefined
  return value
}

function loginUrl(next?: string): string {
  const safe = safeNext(next)
  return safe ? `/api/v1/sso/login?next=${encodeURIComponent(safe)}` : '/api/v1/sso/login'
}

export const authApi = {
  /** URL initiate 302 berkonteks ke SSO pusat (dipakai halaman /login). */
  loginUrl,

  /**
   * Tukar sso-code di BFF: ?code&state dari /auth/callback dikirim sebagai
   * {code, state} (server yang pegang verifier + anon key). Token/refresh TIDAK
   * pernah disimpan di JS. Nilai code/state TIDAK dicatat di log.
   */
  createSession: (code: string, state: string) =>
    apiClient.post<{ success: boolean; data: { id: number; email: string; role: string; linked: boolean; created: boolean; next?: string } }>(
      '/sso/session', { code, state },
    ).then((r) => r.data.data),

  invitation: (token: string) =>
    apiClient.get<InvitationDetails>(`/invitations/${encodeURIComponent(token)}`).then((r) => r.data),

  /** Terima undangan TANPA password; akses diberikan saat login via SSO pusat. */
  acceptInvitation: (token: string) =>
    apiClient.post<{ message: string }>(`/invitations/${encodeURIComponent(token)}/accept`).then((r) => r.data),

  logout: () => apiClient.delete<{ success: boolean; data: { logout_url: string } }>('/sso/logout').then((r) => r.data),

  me: () => apiClient.get<User>('/sso/me').then((r) => r.data),
}

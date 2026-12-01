import { apiClient } from './client'
import type { InvitationDetails, User } from '@/types'

/**
 * SSO pusat Nathara (Model B final). Tidak ada lagi password/token Bearer di
 * JS: sesi = cookie httpOnly "uams-sso" (SameSite=Lax), dikirim otomatis
 * browser karena API base relatif satu domain.
 */
function loginUrl(next?: string): string {
  const safe = next && next.startsWith('/app') && !next.includes('://') && !next.includes('\\') ? next : undefined
  return safe ? `/api/v1/sso/login?next=${encodeURIComponent(safe)}` : '/api/v1/sso/login'
}

export const authApi = {
  /** URL redirect murni ke SSO pusat (dipakai halaman /login). */
  loginUrl,

  /** Validasi JWT handoff -> provision -> cookie sesi app. Dipakai setelah kembali dari SSO pusat. */
  createSession: (token: string) =>
    apiClient.post<{ success: boolean; data: { id: number; email: string; role: string; linked: boolean; created: boolean } }>(
      '/sso/session', { token },
    ).then((r) => r.data.data),

  invitation: (token: string) =>
    apiClient.get<InvitationDetails>(`/invitations/${encodeURIComponent(token)}`).then((r) => r.data),

  /** Terima undangan TANPA password; akses diberikan saat login via SSO pusat. */
  acceptInvitation: (token: string) =>
    apiClient.post<{ message: string }>(`/invitations/${encodeURIComponent(token)}/accept`).then((r) => r.data),

  logout: () => apiClient.delete<{ success: boolean; data: { logout_url: string } }>('/sso/logout').then((r) => r.data),

  me: () => apiClient.get<User>('/sso/me').then((r) => r.data),
}

import { useMutation, useQuery } from '@tanstack/react-query'
import type { AxiosError } from 'axios'
import { useNavigate } from 'react-router-dom'
import { toast } from 'sonner'
import { authApi } from '@/api'
import { useAuthHydrated, useAuthStore } from '@/stores/authStore'
import { queryClient } from '@/lib/queryClient'
import { t } from '@/i18n'

/** Profil sesi SSO saat ini (cookie "uams-sso"). Fetch HANYA pasca-hidrasi persist. */
export function useCurrentUser() {
  const setAuth = useAuthStore((state) => state.setAuth)
  const hasHydrated = useAuthHydrated()
  return useQuery({
    queryKey: ['me'],
    queryFn: () =>
      authApi.me().then((user) => {
        setAuth(user)
        return user
      }),
    enabled: hasHydrated,
    retry: false,
  })
}

export function useInvitation(token: string | null) {
  return useQuery({
    queryKey: ['invitation', token],
    queryFn: () => authApi.invitation(token as string),
    enabled: !!token,
    retry: false,
  })
}

/** Terima undangan TANPA password, lalu arahkan ke pintu SSO. */
export function useAcceptInvitation(token: string) {
  const navigate = useNavigate()

  return useMutation({
    mutationFn: () => authApi.acceptInvitation(token),
    onSuccess: () => {
      toast.success(t('auth.toast.invite_accepted'))
      navigate('/login')
    },
    onError: (error: AxiosError<{ errors?: string[] }>) => {
      toast.error(error.response?.data?.errors?.[0] ?? t('auth.toast.invite_failed'))
    },
  })
}

/** Keluar: hapus sesi app di server + cache lokal, kembali ke /login. */
export function useLogout() {
  const { clearAuth } = useAuthStore()
  const navigate = useNavigate()

  return useMutation({
    mutationFn: () => authApi.logout(),
    onSettled: () => {
      clearAuth()
      queryClient.clear()
      navigate('/login')
    },
  })
}

/** Satu-satunya jalan masuk: initiate 302 berkonteks (PKCE S256) ke SSO pusat. */
export function goToSsoLogin(next?: string) {
  window.location.href = authApi.loginUrl(next)
}

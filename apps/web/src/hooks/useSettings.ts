import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import type { AxiosError } from 'axios'
import { useNavigate } from 'react-router-dom'
import { toast } from 'sonner'
import { queryClient } from '@/lib/queryClient'
import { t } from '@/i18n'
import { settingsApi } from '@/api/settings'
import { useAuthStore } from '@/stores/authStore'
import { useLocaleStore } from '@/lib/localeFormat'
import type { User } from '@/types'

export function useProfile() {
  return useQuery({
    queryKey: ['profile'],
    queryFn: () => settingsApi.profile.get().then((r) => r.data.user),
  })
}

export function useUpdateProfile() {
  const qc = useQueryClient()
  const updateUser = useAuthStore((s) => s.updateUser)
  return useMutation({
    mutationFn: settingsApi.profile.update,
    onSuccess: (res) => {
      qc.invalidateQueries({ queryKey: ['profile'] })
      updateUser(res.data.user)
      toast.success(t('settings.toast.profile_updated'))
    },
    onError: (error: AxiosError<{ error?: { message?: string } }>) =>
      toast.error(error.response?.data?.error?.message ?? t('settings.toast.profile_failed')),
  })
}

export function useSessions() {
  return useQuery({
    queryKey: ['sessions'],
    queryFn: () => settingsApi.sessions.list().then((r) => r.data.sessions),
  })
}

export function useRevokeSession() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.sessions.revoke,
    onSuccess: () => toast.success(t('settings.toast.session_ended')),
    // Also when it was already gone (ended elsewhere): show the list as it is now.
    onSettled: () => qc.invalidateQueries({ queryKey: ['sessions'] }),
    onError: () => toast.error(t('settings.toast.session_end_failed')),
  })
}

export function useRevokeAllSessions() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.sessions.revokeAll,
    onSuccess: (res) =>
      toast.success(t('settings.toast.others_ended', { count: res.data.revoked })),
    onSettled: () => qc.invalidateQueries({ queryKey: ['sessions'] }),
    onError: () => toast.error(t('settings.toast.others_end_failed')),
  })
}

export function useNotificationPreferences() {
  return useQuery({
    queryKey: ['notification_preferences'],
    queryFn: () => settingsApi.notifications.get().then((r) => r.data.preferences),
  })
}

export function useUpdateNotificationPreferences() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.notifications.update,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['notification_preferences'] })
      toast.success('Preferences saved.')
    },
    onError: (error: AxiosError<{ error?: { message?: string } }>) =>
      toast.error(error.response?.data?.error?.message ?? 'Could not save your preferences. Try again.'),
  })
}

export function useOrgSettings() {
  return useQuery({
    queryKey: ['org_settings'],
    queryFn: () => settingsApi.organization.get().then((r) => r.data.organization),
  })
}

export function useUpdateOrgSettings() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.organization.update,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['org_settings'] })
      toast.success('Settings saved.')
    },
    onError: (error: AxiosError<{ error?: { message?: string } }>) =>
      toast.error(error.response?.data?.error?.message ?? 'Failed to save settings.'),
  })
}

/** Public, so the sign-in page can use it too. Falls back to the defaults (the app still works) if it cannot load. */
export function useBranding() {
  return useQuery({
    queryKey: ['branding'],
    queryFn: () => settingsApi.branding.get().then((r) => r.data.branding),
    staleTime: 5 * 60 * 1000,
  })
}

export function useUpdateBranding() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.branding.update,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['branding'] })
      toast.success(t('settings.toast.branding_saved'))
    },
    onError: (error: AxiosError<{ error?: { message?: string } }>) =>
      toast.error(error.response?.data?.error?.message ?? t('settings.toast.branding_failed')),
  })
}

export function useEmailSettings() {
  return useQuery({
    queryKey: ['email_settings'],
    queryFn: () => settingsApi.email.get().then((r) => r.data.smtp),
  })
}

function emailFailure(fallback: string) {
  return (error: AxiosError<{ error?: { message?: string } }>) =>
    toast.error(error.response?.data?.error?.message ?? fallback)
}

export function useUpdateEmailSettings() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.email.update,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['email_settings'] })
      toast.success('Email settings saved.')
    },
    onError: emailFailure('Could not save the email settings.'),
  })
}

export function useRemoveEmailSettings() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.email.remove,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['email_settings'] })
      toast.success('Saved email settings removed.')
    },
    onError: emailFailure('Could not remove the email settings.'),
  })
}

/** The page shows the outcome (and the reason it failed) next to the button, so no toast here. */
export function useTestEmail() {
  return useMutation({ mutationFn: settingsApi.email.test })
}

/** Every signed-in person reads it: it decides how every date and amount is shown. */
export function useLocalization(enabled = true) {
  return useQuery({
    queryKey: ['localization'],
    queryFn: () => settingsApi.localization.get().then((r) => r.data.localization),
    staleTime: 5 * 60 * 1000,
    enabled,
  })
}

export function useUpdateLocalization() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: settingsApi.localization.update,
    onSuccess: (response) => {
      useLocaleStore.getState().setLocale(response.data.localization)
      qc.invalidateQueries({ queryKey: ['localization'] })
      toast.success(t('settings.toast.localization_saved'))
    },
    onError: (error: AxiosError<{ error?: { message?: string } }>) =>
      toast.error(error.response?.data?.error?.message ?? t('settings.toast.localization_failed')),
  })
}

import { Link, useSearchParams } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { Zap } from 'lucide-react'
import { label } from '@/i18n'
import { Button } from '@/components/ui/Button'
import { LanguageSelect } from '@/components/ui/LanguageSelect'
import { PageLoader } from '@/components/shared/PageLoader'
import { useAcceptInvitation, useInvitation, goToSsoLogin } from '@/hooks/useAuth'

function Shell({ children }: { children: React.ReactNode }) {
  return (
    <main className="flex min-h-screen items-center justify-center bg-gray-50 px-4 py-8 dark:bg-gray-900">
      <div className="fixed right-4 top-4 z-10"><LanguageSelect /></div>
      <div className="w-full max-w-md">
        <div className="mb-8 flex flex-col items-center">
          <div className="mb-4 flex h-12 w-12 items-center justify-center rounded-xl bg-brand-600">
            <Zap className="h-6 w-6 text-white" />
          </div>
        </div>
        {children}
      </div>
    </main>
  )
}

// Undangan TANPA password (ADAPT SSO): terima token -> login via SSO pusat
// (linking otomatis via email di sisi server).
export function AcceptInvitePage() {
  const { t } = useTranslation()
  const [params] = useSearchParams()
  const token = params.get('token')
  const { data: invitation, isLoading, isError } = useInvitation(token)
  const { mutate: accept, isPending } = useAcceptInvitation(token ?? '')

  if (token && isLoading) return <PageLoader />

  if (!token || isError || !invitation) {
    return (
      <Shell>
        <div className="rounded-lg border border-gray-200 bg-white p-8 text-center shadow-sm dark:border-gray-700 dark:bg-gray-800">
          <h1 className="text-xl font-bold text-gray-900 dark:text-white">{t('auth.invite.invalid_title')}</h1>
          <p className="mt-2 text-sm text-gray-500 dark:text-gray-400">
            {t('auth.invite.invalid_body')}
          </p>
          <Link to="/login" className="mt-4 inline-block text-sm text-brand-600 dark:text-brand-400 hover:underline">
            {t('auth.invite.go_to_sign_in')}
          </Link>
        </div>
      </Shell>
    )
  }

  return (
    <Shell>
      <div className="mb-6 text-center">
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">
          {t('auth.invite.join', { name: invitation.organization_name })}
        </h1>
        <p className="mt-1 text-sm text-gray-500 dark:text-gray-400">
          {t('auth.invite.welcome', { name: invitation.first_name, role: label('role', invitation.role).toLowerCase() })}
        </p>
      </div>

      <div className="rounded-lg border border-gray-200 bg-white p-8 shadow-sm dark:border-gray-700 dark:bg-gray-800">
        <p className="mb-4 text-center text-sm text-gray-500 dark:text-gray-400">
          {t('auth.invite.sso_help', { email: invitation.email })}
        </p>
        <Button className="w-full" loading={isPending} onClick={() => accept()}>
          {t('auth.invite.submit_sso')}
        </Button>
        <button
          type="button"
          className="mt-2 block w-full text-center text-sm text-gray-500 dark:text-gray-400 hover:underline"
          onClick={() => goToSsoLogin()}
        >
          {t('auth.invite.already_have_sso')}
        </button>
      </div>
    </Shell>
  )
}

import { useSearchParams } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { Zap } from 'lucide-react'
import { Button } from '@/components/ui/Button'
import { LanguageSelect } from '@/components/ui/LanguageSelect'
import { useBranding } from '@/hooks/useSettings'
import { goToSsoLogin } from '@/hooks/useAuth'
import { safeNext } from '@/api'

const SERVER_DEFAULT_HEADLINE = 'Sign in to Nathara UAMS'
const SERVER_DEFAULT_SUBTITLE = 'Manage assets, work orders and maintenance in one place'
const customText = (text: string | null | undefined, serverDefault: string) => (text && text !== serverDefault ? text : null)

// Satu-satunya pintu masuk: 1 tombol -> initiate 302 BERKONTEKS ke SSO pusat
// (PKCE S256). DILARANG input kredensial lokal. safeNext: /app exact atau /app/.
export function LoginPage() {
  const { t } = useTranslation()
  const [searchParams] = useSearchParams()
  const next = safeNext(searchParams.get('next'))
  const ssoError = searchParams.get('error')
  const { data: branding } = useBranding()

  return (
    <main className="flex min-h-screen items-center justify-center bg-gray-50 px-4 dark:bg-gray-900">
      <div className="fixed right-4 top-4 z-10"><LanguageSelect /></div>
      <div className="w-full max-w-md">
        <div className="mb-8 flex flex-col items-center">
          {branding?.logo_url ? (
            <img src={branding.logo_url} alt={branding.name} className="mb-4 h-12 max-w-[14rem] object-contain" />
          ) : (
            <div className="mb-4 flex h-12 w-12 items-center justify-center rounded-xl bg-brand-600">
              <Zap className="h-6 w-6 text-white" />
            </div>
          )}
          <h1 className="text-2xl font-bold text-gray-900 dark:text-white">
            {customText(branding?.login_headline, SERVER_DEFAULT_HEADLINE) ?? t('auth.login.headline')}
          </h1>
          <p className="mt-1 text-sm text-gray-500 dark:text-gray-400">
            {customText(branding?.login_subtitle, SERVER_DEFAULT_SUBTITLE) ?? t('auth.login.subtitle')}
          </p>
        </div>

        {ssoError && (
          <div role="alert" className="mb-4 rounded-md border border-red-300 bg-red-50 p-3 text-sm text-red-800 dark:border-red-700 dark:bg-red-950/30 dark:text-red-200">
            {t('auth.login.sso_failed')}
          </div>
        )}

        <div className="rounded-lg border border-gray-200 bg-white p-8 shadow-sm dark:border-gray-700 dark:bg-gray-800">
          <Button className="w-full" onClick={() => goToSsoLogin(next)}>
            {t('auth.login.sign_in_sso')}
          </Button>
          <p className="mt-4 text-center text-sm text-gray-500 dark:text-gray-400">
            {t('auth.login.sso_help')}
          </p>
        </div>
      </div>
    </main>
  )
}

import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { ShieldAlert } from 'lucide-react'

// Guard SSO: role == 'admin' AND scope == 'UAMS' exact-match, default-deny.
// Selain itu -> 403 jelas "hubungi admin".
export function ForbiddenPage() {
  const { t } = useTranslation()
  return (
    <main className="flex min-h-screen items-center justify-center bg-gray-50 px-4 dark:bg-gray-900">
      <div className="w-full max-w-md text-center">
        <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-xl bg-red-100 dark:bg-red-950">
          <ShieldAlert className="h-6 w-6 text-red-700 dark:text-red-300" />
        </div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">{t('auth.forbidden.title')}</h1>
        <p className="mt-2 text-sm text-gray-500 dark:text-gray-400">{t('auth.forbidden.body')}</p>
        <Link to="/login" className="mt-4 inline-block text-sm text-brand-600 dark:text-brand-400 hover:underline">
          {t('auth.forbidden.back_to_login')}
        </Link>
      </div>
    </main>
  )
}

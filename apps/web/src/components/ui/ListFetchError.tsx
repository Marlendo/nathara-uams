import { AlertTriangle, RefreshCw } from 'lucide-react'
import { Button } from '@/components/ui/Button'
import { t } from '@/i18n'

interface ListFetchErrorProps {
  retryAfter?: number
  onRetry: () => void
}

/** Gagal karena throttle: jujur "Terlalu sering", bukan silently empty. */
export function ListFetchError({ retryAfter, onRetry }: ListFetchErrorProps) {
  return (
    <div role="alert" className="flex flex-wrap items-center justify-center gap-3 rounded-lg border border-amber-300 bg-amber-50 p-6 text-sm text-amber-900 dark:border-amber-700 dark:bg-amber-950/30 dark:text-amber-200">
      <AlertTriangle className="h-5 w-5 shrink-0" aria-hidden="true" />
      <p className="font-medium">
        {t('common.rate_limited')}
        {retryAfter != null ? ` · ${retryAfter}s` : ''}
      </p>
      <Button size="sm" variant="outline" onClick={onRetry}>
        <RefreshCw className="mr-1.5 h-4 w-4" aria-hidden="true" />
        {t('common.actions.retry')}
      </Button>
    </div>
  )
}

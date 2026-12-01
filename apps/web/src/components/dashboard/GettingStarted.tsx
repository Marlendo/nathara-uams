import { useTranslation } from 'react-i18next'
import { Link } from 'react-router-dom'
import { CheckCircle2, Circle, Upload, X } from 'lucide-react'
import { Button } from '@/components/ui/Button'
import { Card, CardContent } from '@/components/ui/Card'
import { useDismissGettingStarted, useGettingStarted } from '@/hooks/useGettingStarted'

/**
 * The first three things to do, ticked off from what is really in the install, for the administrator.
 * (Sample-data demo DIMATIKAN: SEED_DB=false; kontroler sample dihapus di BE.)
 */
export function GettingStarted() {
  const { t } = useTranslation()
  const { data: guide } = useGettingStarted()
  const dismiss = useDismissGettingStarted()

  return (
    <>
      {guide && !guide.dismissed && !guide.all_done && (
        <Card>
          <CardContent className="space-y-4 p-5">
            <div className="flex items-start justify-between gap-3">
              <div>
                <h2 className="font-semibold text-gray-900 dark:text-gray-100">{t('dashboard.start.title')}</h2>
                <p className="text-sm text-gray-500 dark:text-gray-400">{t('dashboard.start.intro')}</p>
              </div>
              <button onClick={() => dismiss.mutate()} aria-label={t('dashboard.start.dismiss')} className="rounded p-1 text-gray-500 dark:text-gray-400 hover:bg-gray-100 hover:text-gray-600 dark:hover:bg-gray-700">
                <X className="h-4 w-4" />
              </button>
            </div>

            <ol className="space-y-3">
              {guide.steps.map((step) => (
                <li key={step.key} className="flex items-start gap-3">
                  {step.done ? <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-green-700 dark:text-green-400" aria-label={t('dashboard.start.done')} /> : <Circle className="mt-0.5 h-5 w-5 shrink-0 text-gray-300" aria-label={t('dashboard.start.not_done')} />}
                  <div className="flex-1">
                    <p className={step.done ? 'text-sm font-medium text-gray-500 dark:text-gray-400 line-through' : 'text-sm font-medium text-gray-900 dark:text-gray-100'}>{t(`dashboard.start.steps.${step.key}.title`, { defaultValue: step.title })}</p>
                    <p className="text-xs text-gray-500 dark:text-gray-400">{t(`dashboard.start.steps.${step.key}.description`, { defaultValue: step.description })}</p>
                  </div>
                  {!step.done && <Link to={step.path}><Button size="sm" variant="outline">{t('dashboard.start.go')}</Button></Link>}
                </li>
              ))}
            </ol>

            <div className="flex flex-wrap items-center gap-2 border-t border-gray-100 pt-3 dark:border-gray-700">
              <Link to="/import"><Button size="sm" variant="ghost"><Upload className="h-4 w-4" /> {t('dashboard.start.import')}</Button></Link>
            </div>
          </CardContent>
        </Card>
      )}
    </>
  )
}

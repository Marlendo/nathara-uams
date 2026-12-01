import { formatDate } from '@/lib/localeFormat'

export function PrintHeader({ reportTitle, dateRange }: { reportTitle: string; dateRange: string }) {
  return (
    <div className="hidden print:block mb-6 pb-4 border-b border-gray-200">
      <div className="flex items-start justify-between">
        <div>
          <h1 className="text-xl font-bold text-gray-900">Nathara UAMS CMMS</h1>
          <p className="text-lg font-semibold text-gray-700 dark:text-gray-200 mt-1">{reportTitle}</p>
        </div>
        <div className="text-right text-sm text-gray-500 dark:text-gray-400">
          <p>{dateRange}</p>
          <p>Generated {formatDate(new Date())}</p>
        </div>
      </div>
    </div>
  )
}

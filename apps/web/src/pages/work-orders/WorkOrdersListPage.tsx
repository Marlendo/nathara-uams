import { useTranslation } from 'react-i18next'
import { useState, useMemo, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import { Plus, Download, LayoutGrid, List, Calendar, Plus as PlusIcon } from 'lucide-react'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/Button'
import { PageHeader } from '@/components/ui/PageHeader'
import { useWorkOrders } from '@/hooks/useWorkOrders'
import { useAuthStore } from '@/stores/authStore'
import { rateLimitInfo, useListSearch } from '@/hooks/useListSearch'
import { ListFetchError } from '@/components/ui/ListFetchError'
import { WorkOrderFilters, type WorkOrderFilterState } from '@/components/work-orders/WorkOrderFilters'
import { WorkOrderKanbanBoard } from '@/components/work-orders/WorkOrderKanbanBoard'
import { WorkOrderCalendarView } from '@/components/work-orders/WorkOrderCalendarView'
import { WorkOrdersTable } from '@/components/work-orders/WorkOrdersTable'
import { WorkOrderStats } from '@/components/work-orders/WorkOrderStats'
import type { WorkOrder } from '@/types'

type ViewMode = 'kanban' | 'table' | 'calendar'
type TabId = 'all' | 'my' | 'overdue' | 'unassigned' | 'pending_verify' | 'needs_approval'

const TABS: { id: TabId; roles?: string[] }[] = [
  { id: 'all' },
  { id: 'my' },
  { id: 'overdue' },
  { id: 'unassigned', roles: ['admin', 'manager'] },
  { id: 'pending_verify', roles: ['admin', 'manager'] },
  { id: 'needs_approval', roles: ['admin', 'manager'] },
]

function filterWorkOrders(
  workOrders: WorkOrder[],
  filters: WorkOrderFilterState,
  tab: TabId,
  userId?: number,
): WorkOrder[] {
  let result = workOrders

  // Tab filters
  if (tab === 'my' && userId) {
    result = result.filter((wo) => wo.assignee_id === userId)
  } else if (tab === 'overdue') {
    result = result.filter(
      (wo) =>
        wo.due_date &&
        new Date(wo.due_date) < new Date() &&
        !['completed', 'verified', 'cancelled'].includes(wo.status),
    )
  } else if (tab === 'unassigned') {
    result = result.filter((wo) => !wo.assignee_id)
  } else if (tab === 'pending_verify') {
    result = result.filter((wo) => wo.status === 'completed')
  }

  // Search
  if (filters.search) {
    const q = filters.search.toLowerCase()
    result = result.filter(
      (wo) =>
        wo.title.toLowerCase().includes(q) ||
        wo.work_order_number.toLowerCase().includes(q) ||
        wo.asset?.name.toLowerCase().includes(q),
    )
  }

  // Status
  if (filters.statuses.length > 0) {
    result = result.filter((wo) => filters.statuses.includes(wo.status))
  }

  // Priority
  if (filters.priorities.length > 0) {
    result = result.filter((wo) => filters.priorities.includes(wo.priority))
  }

  // Overdue only
  if (filters.overdue_only) {
    result = result.filter(
      (wo) =>
        wo.due_date &&
        new Date(wo.due_date) < new Date() &&
        !['completed', 'verified', 'cancelled'].includes(wo.status),
    )
  }

  return result
}

export function WorkOrdersListPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuthStore()
  const isManager = user?.role === 'admin' || user?.role === 'manager'

  const defaultView: ViewMode = isManager ? 'kanban' : 'table'
  const [view, setView] = useState<ViewMode>(
    () => (localStorage.getItem('fixflow-wo-view') as ViewMode) ?? defaultView,
  )
  const [tab, setTab] = useState<TabId>('all')
  const [filters, setFilters] = useState<WorkOrderFilterState>({
    search: '',
    statuses: [],
    priorities: [],
  })
  const [selectedIds, setSelectedIds] = useState<Set<number>>(new Set())
  const [page, setPage] = useState(1)
  const listSearch = useListSearch()
  const PER_PAGE = 25

  const queryParams = useMemo(() => {
    const p: Record<string, unknown> = {}
    if (listSearch.applied) p.search = listSearch.applied
    if (filters.statuses.length) p.status = filters.statuses.join(',')
    if (filters.priorities.length) p.priority = filters.priorities.join(',')
    if (tab === 'overdue' || filters.overdue_only) p.overdue = true
    if (tab === 'my') p.my_work_orders = true
    if (tab === 'unassigned') p.unassigned = true
    if (tab === 'pending_verify') p.status = 'completed'
    if (tab === 'needs_approval') p.needs_approval = true
    return p
  }, [filters.statuses, filters.priorities, filters.overdue_only, listSearch.applied, tab])

  const { data, isLoading, isError, error, refetch } = useWorkOrders(queryParams)
  const rateLimit = rateLimitInfo(error)
  const workOrders = data?.work_orders ?? []

  const filtered = useMemo(
    () => filterWorkOrders(workOrders, { ...filters, search: listSearch.applied }, tab, user?.id),
    [workOrders, filters, listSearch.applied, tab, user?.id],
  )

  const paginated = filtered.slice((page - 1) * PER_PAGE, page * PER_PAGE)
  const totalPages = Math.ceil(filtered.length / PER_PAGE)

  const setViewPersisted = useCallback((v: ViewMode) => {
    setView(v)
    localStorage.setItem('fixflow-wo-view', v)
  }, [])

  const openCount = workOrders.filter((wo) =>
    ['open', 'assigned', 'in_progress'].includes(wo.status),
  ).length

  const visibleTabs = TABS.filter(
    (tabItem) => !tabItem.roles || (user && tabItem.roles.includes(user.role)),
  )

  const tabCounts: Record<TabId, number> = {
    all: workOrders.length,
    my: workOrders.filter((wo) => wo.assignee_id === user?.id).length,
    overdue: workOrders.filter(
      (wo) =>
        wo.due_date &&
        new Date(wo.due_date) < new Date() &&
        !['completed', 'verified', 'cancelled'].includes(wo.status),
    ).length,
    unassigned: workOrders.filter((wo) => !wo.assignee_id && wo.status === 'open').length,
    pending_verify: workOrders.filter((wo) => wo.status === 'completed').length,
    // The list does not say which work needs approving: the server picks them, so only this tab can count them.
    needs_approval: tab === 'needs_approval' ? workOrders.length : 0,
  }

  const stats = {
    open: workOrders.filter((wo) => wo.status === 'open').length,
    in_progress: workOrders.filter((wo) => wo.status === 'in_progress').length,
    completed_this_month: workOrders.filter((wo) => wo.status === 'completed').length,
    overdue: tabCounts.overdue,
  }

  return (
    <div className="space-y-4">
      <PageHeader
        title={t('workOrders.page.title')}
        description={t('workOrders.list.open_count', { count: openCount })}
        actions={
          <div className="flex items-center gap-2">
            {isManager && (
              <Button variant="outline" size="sm">
                <Download className="h-4 w-4" />
                {t('common.actions.export')}
              </Button>
            )}
            <Button onClick={() => navigate('/work-orders/new')}>
              <Plus className="h-4 w-4" />
              {t('workOrders.page.new')}
            </Button>
          </div>
        }
      />

      {/* Stats */}
      <WorkOrderStats stats={stats} />

      {/* Filters */}
      <div
        className="sticky top-16 z-10 rounded-lg border border-gray-200 bg-white p-3 shadow-sm dark:border-gray-700 dark:bg-gray-900"
        onKeyDown={(event) => { if (event.key === 'Enter') { listSearch.submit(filters.search); setPage(1) } }}
      >
        <WorkOrderFilters
          filters={filters}
          onChange={(f) => {
            setFilters(f)
            setPage(1)
          }}
          showAssigneeFilter={isManager}
        />
        <div className="mt-2 flex justify-end">
          <Button size="sm" onClick={() => { listSearch.submit(filters.search); setPage(1) }}>{t('common.actions.search')}</Button>
        </div>
      </div>

      {isError && rateLimit.limited && (
        <ListFetchError retryAfter={rateLimit.retryAfter} onRetry={() => refetch()} />
      )}

      {/* Tabs + View toggle */}
      <div className="flex items-center justify-between gap-2">
        <div
          className="flex overflow-x-auto border-b border-gray-200 dark:border-gray-700"
          role="tablist"
        >
          {visibleTabs.map((tabItem) => (
            <button
              key={tabItem.id}
              role="tab"
              aria-selected={tab === tabItem.id}
              onClick={() => {
                setTab(tabItem.id)
                setPage(1)
              }}
              className={cn(
                'flex shrink-0 items-center gap-1.5 border-b-2 px-4 py-2 text-sm font-medium transition-colors',
                tab === tabItem.id
                  ? 'border-brand-600 text-brand-600 dark:border-brand-400 dark:text-brand-400'
                  : 'border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:border-gray-600 dark:hover:text-gray-200',
              )}
            >
              {t(`workOrders.list.tab_${tabItem.id}`)}
              {tabCounts[tabItem.id] > 0 && (
                <span className="rounded-full bg-gray-100 px-1.5 py-0.5 text-xs dark:bg-gray-700">
                  {tabCounts[tabItem.id]}
                </span>
              )}
            </button>
          ))}
        </div>

        <div className="flex items-center gap-1 shrink-0">
          {(
            [
              { id: 'kanban', Icon: LayoutGrid },
              { id: 'table', Icon: List },
              { id: 'calendar', Icon: Calendar },
            ] as const
          ).map(({ id, Icon }) => (
            <Button
              key={id}
              variant={view === id ? 'secondary' : 'ghost'}
              size="icon"
              onClick={() => setViewPersisted(id)}
              aria-label={t(`workOrders.list.view_${id}`)}
              title={t(`workOrders.list.view_${id}`)}
            >
              <Icon className="h-4 w-4" />
            </Button>
          ))}
        </div>
      </div>

      {/* Bulk action bar */}
      {selectedIds.size > 0 && (
        <div className="flex items-center gap-3 rounded-lg border border-brand-200 bg-brand-50 px-4 py-2 dark:border-brand-800 dark:bg-brand-900/20">
          <span className="text-sm font-medium text-brand-700 dark:text-brand-300">
            {t('workOrders.list.selected', { count: selectedIds.size })}
          </span>
          {isManager && (
            <>
              <Button variant="outline" size="sm">
                {t('workOrders.list.assign_to')}
              </Button>
              <Button variant="outline" size="sm">
                {t('workOrders.list.change_priority')}
              </Button>
              <Button variant="outline" size="sm" className="text-red-600 dark:text-red-400">
                {t('workOrders.list.cancel_selected')}
              </Button>
            </>
          )}
          <Button variant="outline" size="sm">
            {t('workOrders.list.export_selected')}
          </Button>
          <button
            onClick={() => setSelectedIds(new Set())}
            className="ml-auto text-xs text-gray-500 dark:text-gray-400 underline hover:text-gray-700"
          >
            {t('workOrders.list.clear_selection')}
          </button>
        </div>
      )}

      {/* View content */}
      {view === 'kanban' ? (
        <WorkOrderKanbanBoard workOrders={filtered} />
      ) : view === 'calendar' ? (
        <WorkOrderCalendarView workOrders={filtered} />
      ) : (
        <>
          <WorkOrdersTable
            workOrders={paginated}
            isLoading={isLoading}
            selectedIds={selectedIds}
            onSelectChange={setSelectedIds}
            rowActions={[
              {
                label: t('workOrders.list.view_details'),
                onClick: (wo) => navigate(`/work-orders/${wo.id}`),
              },
              ...(isManager
                ? [
                    {
                      label: t('common.actions.edit'),
                      onClick: (wo: WorkOrder) => navigate(`/work-orders/${wo.id}/edit`),
                    },
                  ]
                : []),
              ...(user?.role === 'technician'
                ? [
                    {
                      label: t('workOrders.list.assign_me'),
                      onClick: () => {},
                      hidden: (wo: WorkOrder) =>
                        !!wo.assignee_id || wo.status !== 'open',
                    },
                  ]
                : []),
              ...(isManager
                ? [
                    {
                      label: t('common.actions.cancel'),
                      onClick: () => {},
                      danger: true,
                      hidden: (wo: WorkOrder) =>
                        ['verified', 'cancelled'].includes(wo.status),
                    },
                  ]
                : []),
            ]}
          />

          {/* Pagination */}
          {totalPages > 1 && (
            <div className="flex items-center justify-between">
              <p className="text-sm text-gray-500 dark:text-gray-400">
                {t('workOrders.list.showing', { from: (page - 1) * PER_PAGE + 1, to: Math.min(page * PER_PAGE, filtered.length), total: filtered.length })}
              </p>
              <div className="flex items-center gap-2">
                <Button
                  variant="outline"
                  size="sm"
                  disabled={page === 1}
                  onClick={() => setPage((p) => p - 1)}
                >
                  {t('common.actions.previous')}
                </Button>
                <span className="text-sm text-gray-600 dark:text-gray-300">
                  {page} / {totalPages}
                </span>
                <Button
                  variant="outline"
                  size="sm"
                  disabled={page === totalPages}
                  onClick={() => setPage((p) => p + 1)}
                >
                  {t('common.actions.next')}
                </Button>
              </div>
            </div>
          )}
        </>
      )}

      {/* Mobile FAB */}
      <button
        onClick={() => navigate('/work-orders/new')}
        className="fixed bottom-6 right-6 flex h-14 w-14 items-center justify-center rounded-full bg-brand-600 text-white shadow-lg hover:bg-brand-700 sm:hidden"
        aria-label={t('workOrders.list.new_fab')}
      >
        <PlusIcon className="h-6 w-6" />
      </button>
    </div>
  )
}

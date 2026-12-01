import { NavLink } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  LayoutDashboard,
  Wrench,
  Package,
  Boxes,
  Building2,
  ShoppingCart,
  ClipboardList,
  Radio,
  BarChart3,
  Settings,
  ChevronLeft,
  ChevronRight,
  Zap,
  CalendarDays,
} from 'lucide-react'
import { cn } from '@/lib/utils'
import { useUiStore } from '@/stores/uiStore'
import { useBranding } from '@/hooks/useSettings'
import { useAuthStore } from '@/stores/authStore'
import type { Role } from '@/types'

interface NavItem {
  /** The key of its name in the translations. */
  label: string
  to: string
  icon: React.ElementType
  roles?: Role[]
}

const NAV_ITEMS: NavItem[] = [
  { label: 'shell.nav.dashboard', to: '/dashboard', icon: LayoutDashboard },
  { label: 'shell.nav.work_orders', to: '/work-orders', icon: ClipboardList },
  { label: 'shell.nav.schedule', to: '/schedule', icon: CalendarDays, roles: ['admin', 'manager'] },
  { label: 'shell.nav.assets', to: '/assets', icon: Package },
  { label: 'shell.nav.parts', to: '/parts', icon: Boxes, roles: ['admin', 'manager', 'technician'] },
  { label: 'shell.nav.vendors', to: '/vendors', icon: Building2, roles: ['admin', 'manager', 'technician'] },
  { label: 'shell.nav.purchasing', to: '/purchasing', icon: ShoppingCart, roles: ['admin', 'manager', 'technician'] },
  { label: 'shell.nav.preventive_maintenance', to: '/preventive-maintenance', icon: Wrench },
  { label: 'shell.nav.iot_alerts', to: '/iot', icon: Radio, roles: ['admin', 'manager', 'technician'] },
  { label: 'shell.nav.reports', to: '/reports', icon: BarChart3, roles: ['admin', 'manager'] },
  { label: 'shell.nav.settings', to: '/settings/profile', icon: Settings },
]

export function Sidebar() {
  const { t } = useTranslation()
  const { sidebarCollapsed, toggleSidebar } = useUiStore()
  const { user } = useAuthStore()
  const { data: branding } = useBranding()

  const visibleItems = NAV_ITEMS.filter(
    (item) => !item.roles || (user && item.roles.includes(user.role)),
  )

  return (
    <aside
      className={cn(
        'fixed inset-y-0 left-0 z-30 flex flex-col border-r border-gray-200 bg-white transition-all duration-300 dark:border-gray-700 dark:bg-gray-800',
        sidebarCollapsed ? 'w-16' : 'w-64',
      )}
    >
      {/* Logo */}
      <div className="flex h-16 items-center border-b border-gray-200 px-4 dark:border-gray-700">
        {branding?.logo_url ? (
          <img
            src={branding.logo_url}
            alt={branding.name}
            className={cn('h-8 object-contain object-left', sidebarCollapsed ? 'w-8' : 'max-w-[11rem]')}
          />
        ) : (
          <div className="flex items-center gap-2">
            <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-brand-600">
              <Zap className="h-4 w-4 text-white" />
            </div>
            {!sidebarCollapsed && (
              <span className="text-lg font-bold text-gray-900 dark:text-white">Nathara UAMS</span>
            )}
          </div>
        )}
      </div>

      {/* Nav */}
      <nav aria-label={t('shell.main_menu')} className="flex-1 overflow-y-auto py-4">
        <ul className="space-y-1 px-2">
          {visibleItems.map((item) => (
            <li key={item.to}>
              <NavLink
                to={item.to}
                className={({ isActive }) =>
                  cn(
                    'flex items-center gap-3 rounded-md px-3 py-2 text-sm font-medium transition-colors',
                    isActive
                      ? 'bg-brand-50 text-brand-700 dark:bg-brand-900/30 dark:text-brand-300'
                      : 'text-gray-600 hover:bg-gray-100 hover:text-gray-900 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-gray-100',
                  )
                }
                title={sidebarCollapsed ? t(item.label) : undefined}
              >
                <item.icon className="h-5 w-5 shrink-0" />
                {!sidebarCollapsed && <span>{t(item.label)}</span>}
              </NavLink>
            </li>
          ))}
        </ul>
      </nav>

      {/* Collapse toggle */}
      <div className="border-t border-gray-200 p-2 dark:border-gray-700">
        <button
          onClick={toggleSidebar}
          className="flex w-full items-center justify-center rounded-md p-2 text-gray-500 dark:text-gray-400 hover:bg-gray-100 hover:text-gray-600 dark:hover:bg-gray-700 dark:hover:text-gray-300"
          aria-label={sidebarCollapsed ? t('shell.sidebar.expand') : t('shell.sidebar.collapse')}
        >
          {sidebarCollapsed ? <ChevronRight className="h-4 w-4" /> : <ChevronLeft className="h-4 w-4" />}
        </button>
      </div>
    </aside>
  )
}

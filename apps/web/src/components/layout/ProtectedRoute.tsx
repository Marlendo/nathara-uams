import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuthHydrated, useAuthStore } from '@/stores/authStore'
import { safeNext } from '@/api'
import type { Role } from '@/types'

interface ProtectedRouteProps {
  allowedRoles?: Role[]
}

// Guard tampilan (single source = server): tanpa sesi -> /login;
// peran tidak diizinkan -> /403. Guard final selalu di API (admin/UAMS).
export function ProtectedRoute({ allowedRoles }: ProtectedRouteProps) {
  const { isAuthenticated, user } = useAuthStore()
  const hasHydrated = useAuthHydrated()
  const location = useLocation()

  // Jangan ambil keputusan dari cache yang belum ter-hydrate (bounce /login kilat).
  if (!hasHydrated) return null

  if (!isAuthenticated) {
    const path = safeNext(location.pathname)
    const next = path ? path + location.search : undefined
    return <Navigate to={next ? `/login?next=${encodeURIComponent(next)}` : '/login'} replace />
  }

  if (allowedRoles && user && !allowedRoles.includes(user.role)) {
    return <Navigate to="/403" replace />
  }

  return <Outlet />
}

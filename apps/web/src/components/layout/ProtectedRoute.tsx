import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuthStore } from '@/stores/authStore'
import type { Role } from '@/types'

interface ProtectedRouteProps {
  allowedRoles?: Role[]
}

// Guard tampilan (single source = server): tanpa sesi -> /login;
// peran tidak diizinkan -> /403. Guard final selalu di API (admin/UAMS).
export function ProtectedRoute({ allowedRoles }: ProtectedRouteProps) {
  const { isAuthenticated, user } = useAuthStore()
  const location = useLocation()

  if (!isAuthenticated) {
    const next = location.pathname.startsWith('/app') ? location.pathname + location.search : undefined
    return <Navigate to={next ? `/login?next=${encodeURIComponent(next)}` : '/login'} replace />
  }

  if (allowedRoles && user && !allowedRoles.includes(user.role)) {
    return <Navigate to="/403" replace />
  }

  return <Outlet />
}

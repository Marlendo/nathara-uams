import { create } from 'zustand'
import { persist } from 'zustand/middleware'
import { clearApiCache } from '@/lib/apiCache'
import type { User } from '@/types'

interface AuthState {
  user: User | null
  isAuthenticated: boolean
  setAuth: (user: User) => void
  clearAuth: () => void
  updateUser: (user: Partial<User>) => void
}

// Sesi = cookie httpOnly "uams-sso" (JS tidak baca). Store ini hanya cache
// profil untuk guard tampilan; BUKAN token. Kebenaran = /sso/me per request.
export const useAuthStore = create<AuthState>()(
  persist(
    (set, get) => ({
      user: null,
      isAuthenticated: false,

      setAuth: (user) => {
        set({ user, isAuthenticated: true })
      },

      clearAuth: () => {
        clearApiCache()
        set({ user: null, isAuthenticated: false })
      },

      updateUser: (partial) => {
        const current = get().user
        if (current) set({ user: { ...current, ...partial } })
      },
    }),
    {
      name: 'nathara-uams-auth',
      partialize: (state) => ({ user: state.user, isAuthenticated: state.isAuthenticated }),
    },
  ),
)

import { useEffect, useState } from 'react'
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
/** Otoritas = cookie httpOnly + /sso/me; store hanya cache profil pasca-hidrasi. */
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

/** Tunggu persist selesai sebelum memutuskan arah navigasi (anti-bounce/loop). */
export function useAuthHydrated() {
  const [hydrated, setHydrated] = useState(() => useAuthStore.persist.hasHydrated())
  useEffect(() => {
    if (useAuthStore.persist.hasHydrated()) {
      setHydrated(true)
      return
    }
    return useAuthStore.persist.onFinishHydration(() => setHydrated(true))
  }, [])
  return hydrated
}

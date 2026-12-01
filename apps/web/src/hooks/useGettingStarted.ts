import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { gettingStartedApi } from '@/api/gettingStarted'

/** Langkah awal administrator (tanpa sample-data demo: SEED_DB=false). */
export function useGettingStarted(enabled = true) {
  return useQuery({
    queryKey: ['getting-started'],
    queryFn: () => gettingStartedApi.get().then((r) => r.data),
    enabled,
    staleTime: 60_000,
  })
}

export function useDismissGettingStarted() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: () => gettingStartedApi.dismiss().then((r) => r.data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['getting-started'] }),
  })
}

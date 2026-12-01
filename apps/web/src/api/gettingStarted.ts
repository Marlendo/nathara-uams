import { apiClient } from './client'

export interface GettingStartedStep {
  key: 'assets' | 'work_order' | 'team'
  title: string
  description: string
  done: boolean
  path: string
}

export interface GettingStarted {
  steps: GettingStartedStep[]
  all_done: boolean
  dismissed: boolean
  sample_loaded: boolean
}

export const gettingStartedApi = {
  get: () => apiClient.get<GettingStarted>('/getting_started'),
  dismiss: () => apiClient.post<GettingStarted>('/getting_started/dismiss'),
}

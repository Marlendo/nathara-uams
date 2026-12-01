import { describe, it, expect, beforeEach, vi } from 'vitest'
import { toast } from 'sonner'
import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { http, HttpResponse } from 'msw'
import { server } from '@/test/server'
import { WorkOrderDetailPage } from '../WorkOrderDetailPage'
import { useAuthStore } from '@/stores/authStore'
import { customField } from '@/test/customFields'
import type { WorkOrder } from '@/types'

vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }))

const mockWO: WorkOrder = {
  id: 1,
  work_order_number: 'WO-000001',
  title: 'Fix Pump-01',
  description: 'The pump is making noise.',
  status: 'in_progress',
  priority: 'high',
  work_order_type: 'corrective',
  source: 'manual',
  organization_id: 1,
  assignee: { id: 2, email: '', full_name: 'Carlos Tech', role: 'technician', organization_id: 1 },
  assignee_id: 2,
  requester: { id: 1, email: '', full_name: 'Alice Admin', role: 'admin', organization_id: 1 },
  requester_id: 1,
  created_at: '2026-01-01T00:00:00Z',
  updated_at: '2026-01-01T00:00:00Z',
}

const completedWO: WorkOrder = { ...mockWO, id: 2, status: 'completed', completed_at: '2026-01-02T00:00:00Z' }

function wrapper({ children }: { children: React.ReactNode }) {
  const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return (
    <QueryClientProvider client={qc}>
      <MemoryRouter initialEntries={['/work-orders/1']}>
        <Routes>
          <Route path="/work-orders/:id" element={children} />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>
  )
}

function completedWrapper({ children }: { children: React.ReactNode }) {
  const qc = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return (
    <QueryClientProvider client={qc}>
      <MemoryRouter initialEntries={['/work-orders/2']}>
        <Routes>
          <Route path="/work-orders/:id" element={children} />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>
  )
}

function setupHandlers(wo = mockWO) {
  server.use(
    http.get(`/api/v1/work_orders/${wo.id}`, () =>
      HttpResponse.json({ data: wo, meta: { request_id: 'test', timestamp: '' } }),
    ),
    http.get(`/api/v1/work_orders/${wo.id}/comments`, () =>
      HttpResponse.json({ comments: [] }),
    ),
    http.get(`/api/v1/work_orders/${wo.id}/attachments`, () =>
      HttpResponse.json({ attachments: [] }),
    ),
    http.get(`/api/v1/work_orders/${wo.id}/parts`, () =>
      HttpResponse.json({ parts: [] }),
    ),
  )
}

describe('WorkOrderDetailPage', () => {
  beforeEach(() => {
    useAuthStore.setState({
      user: { id: 1, email: '', full_name: 'Admin', role: 'admin', organization_id: 1 },
      isAuthenticated: true,
    })
  })

  it('renders all sections correctly', async () => {
    setupHandlers()
    render(<WorkOrderDetailPage />, { wrapper })
    await waitFor(() => expect(screen.getByRole('heading', { name: 'Fix Pump-01' })).toBeInTheDocument())
    expect(screen.getByText('WO-000001')).toBeInTheDocument()
    expect(screen.getByText('The pump is making noise.')).toBeInTheDocument()
  })

  it('shows what is filled in for the custom fields, and only those that are on', async () => {
    server.use(http.get('/api/v1/custom_fields', () => HttpResponse.json({
      custom_fields: [customField({ label: 'Cost centre' }), customField({ label: 'Retired', active: false })],
    })))
    setupHandlers({ ...mockWO, custom_values: { cost_centre: 'CC-7', retired: 'old' } })
    render(<WorkOrderDetailPage />, { wrapper })

    expect(await screen.findByText('CC-7')).toBeInTheDocument()
    expect(screen.getByText('Cost centre')).toBeInTheDocument()
    expect(screen.queryByText('old')).not.toBeInTheDocument()
  })

  it('shows tabs', async () => {
    setupHandlers()
    render(<WorkOrderDetailPage />, { wrapper })
    await waitFor(() => expect(screen.getByRole('heading', { name: 'Fix Pump-01' })).toBeInTheDocument())
    expect(screen.getByRole('tab', { name: /comments/i })).toBeInTheDocument()
    expect(screen.getByRole('tab', { name: /attachments/i })).toBeInTheDocument()
    expect(screen.getByRole('tab', { name: /parts/i })).toBeInTheDocument()
  })

  it('technician sees Start Work button when assigned to them', async () => {
    setupHandlers({ ...mockWO, status: 'assigned', assignee_id: 3 })
    useAuthStore.setState({
      user: { id: 3, email: '', full_name: 'Carlos Tech', role: 'technician', organization_id: 1 },
      isAuthenticated: true,
    })
    server.use(
      http.get('/api/v1/work_orders/1', () =>
        HttpResponse.json({
          data: { ...mockWO, status: 'assigned', assignee_id: 3 },
          meta: { request_id: 'test', timestamp: '' },
        }),
      ),
    )
    render(<WorkOrderDetailPage />, { wrapper })
    await waitFor(() =>
      expect(screen.getByText(/start work/i)).toBeInTheDocument(),
    )
  })

  it('shows the approval notice on work that is over the limit, with the cost for a manager', async () => {
    setupHandlers({ ...mockWO, status: 'assigned', approval_needed: true, expected_cost: '980.00' })
    render(<WorkOrderDetailPage />, { wrapper })

    const notice = await screen.findByRole('status')
    expect(notice).toHaveTextContent(/needs a manager's approval before it can be started/i)
    expect(notice).toHaveTextContent('980.00')
    expect(screen.getByRole('button', { name: 'Approve' })).toBeInTheDocument()
  })

  it('shows the server\'s reason, not a vague one, when Start is refused for want of approval', async () => {
    setupHandlers({ ...mockWO, status: 'assigned', assignee_id: 3 })
    useAuthStore.setState({ user: { id: 3, email: '', full_name: 'Carlos Tech', role: 'technician', organization_id: 1 }, isAuthenticated: true })
    server.use(http.patch('/api/v1/work_orders/1/transition', () =>
      HttpResponse.json({ error: { code: 'APPROVAL_REQUIRED', message: 'A manager has to approve this work order before it is started.' } }, { status: 422 })))
    render(<WorkOrderDetailPage />, { wrapper })

    await userEvent.click(await screen.findByText(/start work/i))

    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('A manager has to approve this work order before it is started.'))
  })

  it('manager sees Verify button on completed WO', async () => {
    setupHandlers(completedWO)
    server.use(
      http.get('/api/v1/work_orders/2', () =>
        HttpResponse.json({
          data: completedWO,
          meta: { request_id: 'test', timestamp: '' },
        }),
      ),
      http.get('/api/v1/work_orders/2/comments', () => HttpResponse.json({ comments: [] })),
      http.get('/api/v1/work_orders/2/attachments', () => HttpResponse.json({ attachments: [] })),
      http.get('/api/v1/work_orders/2/parts', () => HttpResponse.json({ parts: [] })),
    )
    render(<WorkOrderDetailPage />, { wrapper: completedWrapper })
    await waitFor(() =>
      expect(screen.getByText(/verify/i)).toBeInTheDocument(),
    )
  })

  it('technician does not see Verify button', async () => {
    setupHandlers(completedWO)
    useAuthStore.setState({
      user: { id: 3, email: '', full_name: 'Tech', role: 'technician', organization_id: 1 },
      isAuthenticated: true,
    })
    server.use(
      http.get('/api/v1/work_orders/2', () =>
        HttpResponse.json({
          data: completedWO,
          meta: { request_id: 'test', timestamp: '' },
        }),
      ),
      http.get('/api/v1/work_orders/2/comments', () => HttpResponse.json({ comments: [] })),
      http.get('/api/v1/work_orders/2/attachments', () => HttpResponse.json({ attachments: [] })),
      http.get('/api/v1/work_orders/2/parts', () => HttpResponse.json({ parts: [] })),
    )
    render(<WorkOrderDetailPage />, { wrapper: completedWrapper })
    await waitFor(() =>
      expect(screen.getByText('Fix Pump-01')).toBeInTheDocument(),
    )
    expect(screen.queryByText(/verify/i)).not.toBeInTheDocument()
  })

  it('shows not found for missing WO', async () => {
    server.use(
      http.get('/api/v1/work_orders/1', () =>
        HttpResponse.json({ error: 'not found' }, { status: 404 }),
      ),
    )
    render(<WorkOrderDetailPage />, { wrapper })
    await waitFor(() =>
      expect(screen.getByText(/not found or you don't have access/i)).toBeInTheDocument(),
    )
  })
})

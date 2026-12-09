import { useCallback, useEffect, useState } from 'react'
import { isAxiosError } from 'axios'

/**
 * Anti-429 (B-SIMRS-f / SEC-0006 U-3) — cakupan:
 * - fetch-on-submit + `useListSearch`: halaman daftar dengan pencarian server:
 *   Assets, Work Orders, Parts, Vendors, Purchasing, Audit Log (6/6).
 * - `stableListKey` + 429 jujur: halaman laporan yang query-nya memakai objek
 *   `getParams()` (identity berubah tiap render) — 7 halaman laporan + Sites +
 *   Plugin/Saved Reports.
 * - TIDAK dipakai `useListSearch` di: halaman settings/import/portal &
 *   IoT/PM/QRLabel yang filternya murni client-side (tanpa request per ketikan),
 *   serta halaman tanpa kolom cari. Untuk itu retry-no-429 global di
 *   `lib/queryClient.ts` + toast `client.ts` sudah mencukupi (SEC-0006 U-3 Low).
 */

/**
 * Kunci query yang stabil untuk halaman daftar: isi filter diurutkan dan nilai
 * kosong dibuang, sehingga identitas objek/filter yang dibuat ulang tidak
 * menciptakan cache baru (B-SIMRS-f).
 */
export function stableListKey(
  prefix: readonly unknown[],
  params?: object,
): readonly unknown[] {
  if (!params) return [...prefix]
  const entries = Object.entries(params)
    .filter(([, value]) => value !== undefined && value !== null && value !== '')
    .sort(([left], [right]) => left.localeCompare(right))
    .map(([key, value]) => [key, Array.isArray(value) ? [...value].sort() : value] as const)
  return [...prefix, entries]
}

/**
 * Cari dijalankan HANYA saat tombol Cari/Enter (fetch-on-submit), bukan tiap
 * ketikan. `applied` juga di-debounce 150 ms untuk menggabungkan submit cepat
 * sehingga tidak ada dua request yang tumpang tindih (anti-429).
 */
export function useListSearch(initial = '') {
  const [input, setInput] = useState(initial)
  const [submitted, setSubmitted] = useState(initial)
  const [applied, setApplied] = useState(initial)

  useEffect(() => {
    const timer = setTimeout(() => setApplied(submitted), 150)
    return () => clearTimeout(timer)
  }, [submitted])

  const submit = useCallback((value?: string) => setSubmitted((value ?? input).trim()), [input])
  const clear = useCallback((value = '') => {
    setInput(value)
    setSubmitted(value)
  }, [])

  return { input, setInput, submitted, applied, submit, clear }
}

/** 429 jujur: status HTTP atau error.code RATE_LIMITED + retry_after bila ada. */
export function rateLimitInfo(error: unknown): { limited: boolean; retryAfter?: number } {
  if (!isAxiosError(error) || !error.response) return { limited: false }
  const status = error.response.status
  const body = error.response.data as { error?: { code?: string; retry_after?: unknown } } | undefined
  if (status !== 429 && body?.error?.code !== 'RATE_LIMITED') return { limited: false }

  const raw = error.response.headers?.['retry-after'] ?? body?.error?.retry_after
  const seconds = Number(raw)
  return {
    limited: true,
    retryAfter: Number.isFinite(seconds) && seconds > 0 ? Math.ceil(seconds) : undefined,
  }
}

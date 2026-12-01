import { createConsumer } from '@rails/actioncable'

// Sesi SSO "uams-sso" = cookie httpOnly (SameSite=Lax, satu domain): browser
// mengirimnya otomatis saat handshake WebSocket. TANPA token di URL/JS.
export function cableUrl(): string {
  return '/cable'
}

// The library takes a function (and calls it for every connection); its typings only say string.
export const cable = createConsumer(cableUrl as unknown as string)

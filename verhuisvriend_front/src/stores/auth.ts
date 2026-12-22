import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import { accountApi, authApi, type AuthResponse, type RegisterPayload, type User } from '@/services/api'
import { setUnauthorizedHandler, TOKEN_STORAGE_KEY } from '@/services/http'

const USER_STORAGE_KEY = 'vv.user'

function readStoredUser(): User | null {
  try {
    const raw = localStorage.getItem(USER_STORAGE_KEY)
    return raw ? (JSON.parse(raw) as User) : null
  } catch {
    return null
  }
}

/**
 * Single source of truth for the session. Components read `isAuthenticated` reactively
 * instead of polling localStorage, so the UI updates the moment the user signs in or out.
 *
 * The bearer token is kept in localStorage so the session survives reloads. This trades
 * some XSS exposure for simplicity; it is mitigated by a strict CSP, no `v-html`, and
 * server-side token expiry/revocation.
 */
export const useAuthStore = defineStore('auth', () => {
  const token = ref<string | null>(localStorage.getItem(TOKEN_STORAGE_KEY))
  const user = ref<User | null>(token.value ? readStoredUser() : null)

  const isAuthenticated = computed(() => Boolean(token.value))
  const isAdmin = computed(() => user.value?.role === 'admin')

  function setSession(session: AuthResponse) {
    token.value = session.token
    user.value = session.user
    localStorage.setItem(TOKEN_STORAGE_KEY, session.token)
    localStorage.setItem(USER_STORAGE_KEY, JSON.stringify(session.user))
  }

  function setUser(next: User) {
    user.value = next
    localStorage.setItem(USER_STORAGE_KEY, JSON.stringify(next))
  }

  function clearSession() {
    token.value = null
    user.value = null
    localStorage.removeItem(TOKEN_STORAGE_KEY)
    localStorage.removeItem(USER_STORAGE_KEY)
  }

  async function login(email: string, password: string) {
    setSession(await authApi.login({ email, password }))
  }

  async function register(payload: RegisterPayload) {
    setSession(await authApi.register(payload))
  }

  async function logout(everywhere = false) {
    try {
      if (token.value) {
        await (everywhere ? authApi.logoutAll() : authApi.logout())
      }
    } catch {
      // The local session is cleared regardless; the token expires server-side anyway.
    } finally {
      clearSession()
    }
  }

  /** Re-validates a stored token on startup and refreshes the cached profile. */
  async function refreshUser() {
    if (!token.value) return
    try {
      setUser(await accountApi.me())
    } catch {
      // A 401 is handled by the interceptor; other errors keep the cached user.
    }
  }

  return { token, user, isAuthenticated, isAdmin, setSession, setUser, clearSession, login, register, logout, refreshUser }
})

/** Wires the HTTP layer to the store: any 401 on an authenticated request ends the session. */
export function installAuthInterceptor(onSessionExpired: () => void) {
  const auth = useAuthStore()
  setUnauthorizedHandler(() => {
    if (auth.isAuthenticated) {
      auth.clearSession()
      onSessionExpired()
    }
  })
}

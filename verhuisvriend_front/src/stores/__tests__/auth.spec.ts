import { createPinia, setActivePinia } from 'pinia'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import type { AuthResponse, User } from '@/services/api'

const apiMocks = vi.hoisted(() => ({
  login: vi.fn(),
  register: vi.fn(),
  logout: vi.fn(),
  logoutAll: vi.fn(),
  me: vi.fn(),
}))

vi.mock('@/services/api', () => ({
  authApi: {
    login: apiMocks.login,
    register: apiMocks.register,
    logout: apiMocks.logout,
    logoutAll: apiMocks.logoutAll,
  },
  accountApi: { me: apiMocks.me },
}))

import { useAuthStore } from '../auth'

const user: User = {
  id: 'u1',
  name: 'Ada Lovelace',
  email: 'ada@example.com',
  role: 'user',
  preferredLocale: 'en',
  createdAt: '2026-01-01T00:00:00Z',
}

const session: AuthResponse = { user, token: 'plain-token', expiresAt: '2026-02-01T00:00:00Z' }

describe('auth store', () => {
  beforeEach(() => {
    localStorage.clear()
    vi.clearAllMocks()
    setActivePinia(createPinia())
  })

  it('stores the session on login and exposes it reactively', async () => {
    apiMocks.login.mockResolvedValue(session)
    const auth = useAuthStore()
    expect(auth.isAuthenticated).toBe(false)

    await auth.login('ada@example.com', 'Password123')

    expect(apiMocks.login).toHaveBeenCalledWith({ email: 'ada@example.com', password: 'Password123' })
    expect(auth.isAuthenticated).toBe(true)
    expect(auth.user?.name).toBe('Ada Lovelace')
    expect(localStorage.getItem('vv.token')).toBe('plain-token')
  })

  it('restores a persisted session', () => {
    localStorage.setItem('vv.token', 'saved')
    localStorage.setItem('vv.user', JSON.stringify(user))
    const auth = useAuthStore()
    expect(auth.isAuthenticated).toBe(true)
    expect(auth.user?.email).toBe('ada@example.com')
  })

  it('ignores a corrupted cached user', () => {
    localStorage.setItem('vv.token', 'saved')
    localStorage.setItem('vv.user', '{not json')
    expect(useAuthStore().user).toBeNull()
  })

  it('clears the local session even when the logout request fails', async () => {
    apiMocks.login.mockResolvedValue(session)
    apiMocks.logoutAll.mockRejectedValue(new Error('offline'))
    const auth = useAuthStore()
    await auth.login('ada@example.com', 'Password123')

    await auth.logout(true)

    expect(apiMocks.logoutAll).toHaveBeenCalledOnce()
    expect(auth.isAuthenticated).toBe(false)
    expect(localStorage.getItem('vv.token')).toBeNull()
    expect(localStorage.getItem('vv.user')).toBeNull()
  })

  it('derives the admin flag from the role', async () => {
    apiMocks.login.mockResolvedValue({ ...session, user: { ...user, role: 'admin' } })
    const auth = useAuthStore()
    await auth.login('ada@example.com', 'Password123')
    expect(auth.isAdmin).toBe(true)
  })
})

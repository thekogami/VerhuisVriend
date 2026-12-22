import axios, { AxiosError } from 'axios'
import i18n from '@/i18n'

export const TOKEN_STORAGE_KEY = 'vv.token'

/** Same-origin by default: the Vite dev server and nginx both proxy `/api` to the backend. */
export const API_BASE_URL = import.meta.env.VITE_API_BASE_URL || '/api/v1'

export const http = axios.create({
  baseURL: API_BASE_URL,
  timeout: 15_000,
  headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
})

http.interceptors.request.use((config) => {
  const token = localStorage.getItem(TOKEN_STORAGE_KEY)
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

type UnauthorizedHandler = () => void
let onUnauthorized: UnauthorizedHandler | null = null

/** Registered by the auth store so an expired/revoked session signs the user out everywhere. */
export function setUnauthorizedHandler(handler: UnauthorizedHandler | null) {
  onUnauthorized = handler
}

http.interceptors.response.use(
  (response) => response,
  (error: AxiosError) => {
    const sentToken = Boolean(error.config?.headers?.Authorization)
    if (error.response?.status === 401 && sentToken) {
      onUnauthorized?.()
    }
    return Promise.reject(error)
  },
)

/** Vapor errors are `{ "error": true, "reason": "..." }`. */
interface ApiErrorBody {
  error?: boolean
  reason?: string
}

/**
 * Turns any thrown value into a human-readable message.
 * Server-provided reasons are rendered as plain text only (never as HTML).
 */
export function getErrorMessage(error: unknown, fallback?: string): string {
  const t = i18n.global.t
  if (axios.isAxiosError<ApiErrorBody>(error)) {
    if (!error.response) {
      return error.code === 'ECONNABORTED' ? t('errors.timeout') : t('errors.network')
    }
    if (error.response.status === 429) {
      return t('errors.rateLimited')
    }
    const reason = error.response.data?.reason
    if (typeof reason === 'string' && reason.trim()) {
      return reason
    }
  }
  return fallback ?? t('errors.generic')
}

export function getErrorStatus(error: unknown): number | undefined {
  return axios.isAxiosError(error) ? error.response?.status : undefined
}

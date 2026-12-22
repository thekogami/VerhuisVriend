import { AxiosError, AxiosHeaders, type AxiosResponse } from 'axios'
import { beforeEach, describe, expect, it } from 'vitest'
import i18n from '@/i18n'
import { getErrorMessage, getErrorStatus } from '../http'

function axiosError(status?: number, data?: unknown, code?: string): AxiosError {
  const config = { headers: new AxiosHeaders() }
  const response = status
    ? ({ status, data, statusText: '', headers: {}, config } as AxiosResponse)
    : undefined
  return new AxiosError('request failed', code, config, undefined, response)
}

describe('getErrorMessage', () => {
  beforeEach(() => {
    i18n.global.locale.value = 'en'
  })

  it('surfaces the server-provided reason as plain text', () => {
    expect(getErrorMessage(axiosError(409, { error: true, reason: 'Email already registered.' }))).toBe(
      'Email already registered.',
    )
  })

  it('maps network failures and timeouts to friendly messages', () => {
    expect(getErrorMessage(axiosError())).toBe(i18n.global.t('errors.network'))
    expect(getErrorMessage(axiosError(undefined, undefined, 'ECONNABORTED'))).toBe(i18n.global.t('errors.timeout'))
  })

  it('explains rate limiting', () => {
    expect(getErrorMessage(axiosError(429, { reason: 'Too Many Requests' }))).toBe(i18n.global.t('errors.rateLimited'))
  })

  it('uses the fallback, then the generic message, for unknown errors', () => {
    expect(getErrorMessage(new Error('boom'), 'Custom')).toBe('Custom')
    expect(getErrorMessage(axiosError(500, { reason: '  ' }))).toBe(i18n.global.t('errors.generic'))
  })

  it('follows the active locale', () => {
    i18n.global.locale.value = 'nl'
    expect(getErrorMessage(axiosError())).not.toBe(i18n.global.t('errors.network', {}, { locale: 'en' }))
  })
})

describe('getErrorStatus', () => {
  it('reads the HTTP status only from axios errors', () => {
    expect(getErrorStatus(axiosError(404))).toBe(404)
    expect(getErrorStatus(new Error('x'))).toBeUndefined()
  })
})

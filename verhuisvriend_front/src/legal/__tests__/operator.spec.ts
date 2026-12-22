import { afterEach, describe, expect, it, vi } from 'vitest'

const FULL = {
  VITE_LEGAL_NAME: 'Example B.V.',
  VITE_LEGAL_ADDRESS: 'Damrak 1, 1012 LG Amsterdam, The Netherlands',
  VITE_LEGAL_EMAIL: 'hello@example.nl',
  VITE_LEGAL_KVK: '12345678',
  VITE_LEGAL_VAT: 'NL000000000B01',
  VITE_HOSTING_PROVIDER: 'Example Hosting, Germany',
}

async function loadWith(env: Record<string, string>) {
  vi.resetModules()
  for (const [key, value] of Object.entries(env)) vi.stubEnv(key, value)
  return import('../operator')
}

describe('operator details', () => {
  afterEach(() => vi.unstubAllEnvs())

  it('falls back to visible placeholders when nothing is configured', async () => {
    const empty = Object.fromEntries(Object.keys(FULL).map((key) => [key, '']))
    const { OPERATOR, operatorIsConfigured } = await loadWith(empty)
    expect(operatorIsConfigured).toBe(false)
    expect(OPERATOR.kvkNumber).toEqual({ text: '[KVK NUMBER]', isPlaceholder: true })
  })

  it('treats whitespace as missing', async () => {
    const { OPERATOR, operatorIsConfigured } = await loadWith({ ...FULL, VITE_LEGAL_VAT: '   ' })
    expect(OPERATOR.vatNumber.isPlaceholder).toBe(true)
    expect(operatorIsConfigured).toBe(false)
  })

  it('is configured once every value is set', async () => {
    const { OPERATOR, operatorIsConfigured } = await loadWith(FULL)
    expect(operatorIsConfigured).toBe(true)
    expect(OPERATOR.legalName).toEqual({ text: 'Example B.V.', isPlaceholder: false })
  })
})

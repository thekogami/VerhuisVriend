import { describe, expect, it } from 'vitest'
import { safeRedirect } from '../redirect'

describe('safeRedirect', () => {
  it.each(['/plan', '/moves/123?tab=notes', '/neighborhoods#map'])('allows same-origin path %s', (path) => {
    expect(safeRedirect(path)).toBe(path)
  })

  it.each([
    '//evil.example',
    '/\\evil.example',
    'https://evil.example',
    'javascript:alert(1)',
    '/\t/evil.example',
    '',
    undefined,
    ['/plan'],
  ])('falls back for unsafe value %j', (value) => {
    expect(safeRedirect(value)).toBe('/dashboard')
  })

  it('uses a custom fallback', () => {
    expect(safeRedirect('//x', '/')).toBe('/')
  })
})

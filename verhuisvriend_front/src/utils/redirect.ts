/**
 * Accepts only same-origin, path-absolute redirect targets ("/plan?x=1").
 * Rejects protocol-relative URLs ("//evil.com"), backslash variants that browsers
 * normalise to "//" ("/\\evil.com"), absolute URLs and non-strings, so a crafted
 * `?redirect=` link cannot bounce a freshly signed-in user to another site.
 */
export function safeRedirect(value: unknown, fallback = '/dashboard'): string {
  if (typeof value !== 'string' || !value.startsWith('/')) return fallback
  const second = value.charAt(1)
  if (second === '/' || second === '\\') return fallback
  // Control characters (tabs/newlines are stripped by URL parsers) could hide a "//".
  if (/[\u0000-\u001f\u007f]/.test(value)) return fallback
  return value
}

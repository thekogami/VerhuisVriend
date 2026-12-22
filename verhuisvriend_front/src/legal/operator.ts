/**
 * Who operates the service (GDPR "controller", Dutch "handelsregister" details).
 *
 * Fill these in through build-time environment variables (see `.env.example`) once the company
 * is registered with the KvK. Until then the legal pages show clearly marked placeholders and a
 * warning banner, so the site is never published with silently missing legal details.
 */
const env = import.meta.env

function value(raw: string | undefined, placeholder: string) {
  const trimmed = raw?.trim()
  return trimmed ? { text: trimmed, isPlaceholder: false } : { text: placeholder, isPlaceholder: true }
}

export const OPERATOR = {
  tradeName: 'VerhuisVriend',
  legalName: value(env.VITE_LEGAL_NAME, '[LEGAL NAME]'),
  address: value(env.VITE_LEGAL_ADDRESS, '[STREET AND NUMBER, POSTCODE CITY, THE NETHERLANDS]'),
  email: value(env.VITE_LEGAL_EMAIL, '[CONTACT EMAIL]'),
  kvkNumber: value(env.VITE_LEGAL_KVK, '[KVK NUMBER]'),
  vatNumber: value(env.VITE_LEGAL_VAT, '[VAT NUMBER]'),
  hostingProvider: value(env.VITE_HOSTING_PROVIDER, '[HOSTING PROVIDER AND COUNTRY]'),
}

/** Must match `TERMS_VERSION` on the API. Bump both when the legal texts change materially. */
export const LEGAL_VERSION = '2026-12-22'

export const operatorIsConfigured = Object.values(OPERATOR).every(
  (entry) => typeof entry === 'string' || !entry.isPlaceholder,
)

/// <reference types="vite/client" />

interface ImportMetaEnv {
  /** Base URL of the API. Defaults to the same-origin `/api/v1` (proxied in dev and by nginx). */
  readonly VITE_API_BASE_URL?: string

  /** Map tiles. Defaults to the OpenStreetMap tile server (keep the CSP in nginx.conf in sync). */
  readonly VITE_MAP_TILE_URL?: string
  readonly VITE_MAP_ATTRIBUTION?: string

  /** Operator details shown on the legal pages (see src/legal/operator.ts). */
  readonly VITE_LEGAL_NAME?: string
  readonly VITE_LEGAL_ADDRESS?: string
  readonly VITE_LEGAL_EMAIL?: string
  readonly VITE_LEGAL_KVK?: string
  readonly VITE_LEGAL_VAT?: string
  readonly VITE_HOSTING_PROVIDER?: string
}

interface ImportMeta {
  readonly env: ImportMetaEnv
}

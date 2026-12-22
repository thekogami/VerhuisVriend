import { useI18n } from 'vue-i18n'

/** Locale-aware formatters bound to the active UI language. */
export function useFormat() {
  const { locale } = useI18n()

  const currency = (value?: number | null) =>
    value == null
      ? '—'
      : new Intl.NumberFormat(locale.value, { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 }).format(value)

  const date = (iso?: string | null, style: 'short' | 'long' = 'short') => {
    if (!iso) return ''
    return new Intl.DateTimeFormat(locale.value, {
      timeZone: 'UTC',
      day: 'numeric',
      month: style === 'long' ? 'long' : 'short',
      year: 'numeric',
    }).format(new Date(iso))
  }

  const decimal = (value?: number | null, digits = 1) =>
    value == null ? '—' : new Intl.NumberFormat(locale.value, { maximumFractionDigits: digits }).format(value)

  const integer = (value?: number | null) =>
    value == null ? '—' : new Intl.NumberFormat(locale.value, { maximumFractionDigits: 0 }).format(value)

  const percent = (ratio: number) => new Intl.NumberFormat(locale.value, { style: 'percent' }).format(ratio)

  return { currency, date, decimal, integer, percent }
}

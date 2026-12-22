import { createI18n } from 'vue-i18n'
import en from './locales/en.json'
import nl from './locales/nl.json'
import de from './locales/de.json'
import fr from './locales/fr.json'
import pt from './locales/pt.json'
import es from './locales/es.json'

export const SUPPORTED_LOCALES = ['en', 'nl', 'pt', 'es', 'de', 'fr'] as const
export type AppLocale = (typeof SUPPORTED_LOCALES)[number]
export const LOCALE_STORAGE_KEY = 'vv.locale'

function isSupported(value: string | null | undefined): value is AppLocale {
  return !!value && (SUPPORTED_LOCALES as readonly string[]).includes(value)
}

/** Saved choice → browser language → English. */
function initialLocale(): AppLocale {
  const saved = localStorage.getItem(LOCALE_STORAGE_KEY)
  if (isSupported(saved)) return saved
  const browser = navigator.language?.slice(0, 2).toLowerCase()
  return isSupported(browser) ? browser : 'en'
}

type MessageSchema = typeof en

const i18n = createI18n<[MessageSchema], AppLocale, false>({
  legacy: false,
  locale: initialLocale(),
  fallbackLocale: 'en',
  messages: { en, nl, de, fr, pt, es },
})

export function setLocale(locale: string) {
  if (!isSupported(locale)) return
  i18n.global.locale.value = locale
  localStorage.setItem(LOCALE_STORAGE_KEY, locale)
  document.documentElement.lang = locale
}

document.documentElement.lang = i18n.global.locale.value

export default i18n

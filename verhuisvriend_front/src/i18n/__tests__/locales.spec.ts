import { describe, expect, it } from 'vitest'
import en from '../locales/en.json'
import nl from '../locales/nl.json'
import pt from '../locales/pt.json'
import es from '../locales/es.json'
import de from '../locales/de.json'
import fr from '../locales/fr.json'

type Messages = { [key: string]: string | Messages }

function flatten(messages: Messages, prefix = ''): Record<string, string> {
  return Object.entries(messages).reduce<Record<string, string>>((acc, [key, value]) => {
    const path = prefix + key
    if (typeof value === 'string') acc[path] = value
    else Object.assign(acc, flatten(value, `${path}.`))
    return acc
  }, {})
}

const reference = flatten(en)
const placeholders = (text: string) => (text.match(/\{\w+\}/g) ?? []).sort()
const pluralForms = (text: string) => text.split('|').length

describe.each(Object.entries({ nl, pt, es, de, fr }))('%s locale', (_, messages) => {
  const flat = flatten(messages as Messages)

  it('has exactly the same keys as English', () => {
    expect(Object.keys(flat).sort()).toEqual(Object.keys(reference).sort())
  })

  it('keeps placeholders and plural forms intact', () => {
    for (const [key, english] of Object.entries(reference)) {
      const translated = flat[key] ?? ''
      expect(placeholders(translated), key).toEqual(placeholders(english))
      expect(pluralForms(translated), key).toBe(pluralForms(english))
      expect(translated.trim(), key).not.toBe('')
    }
  })
})

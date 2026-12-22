import { describe, expect, it } from 'vitest'
import { daysUntil, fromApiDate, toApiDate, todayInputValue } from '../dates'

describe('toApiDate', () => {
  it('anchors a calendar day at noon UTC without fractional seconds', () => {
    expect(toApiDate('2026-09-01')).toBe('2026-09-01T12:00:00Z')
  })

  it('rejects anything that is not YYYY-MM-DD', () => {
    expect(() => toApiDate('01/09/2026')).toThrow()
    expect(() => toApiDate('')).toThrow()
  })
})

describe('fromApiDate', () => {
  it('round-trips with toApiDate', () => {
    expect(fromApiDate(toApiDate('2027-02-28'))).toBe('2027-02-28')
  })

  it('returns an empty string for missing values', () => {
    expect(fromApiDate(null)).toBe('')
    expect(fromApiDate(undefined)).toBe('')
  })
})

describe('daysUntil', () => {
  const now = new Date(2026, 5, 10, 23, 30) // 10 June 2026, late evening local time

  it('counts whole calendar days regardless of the time of day', () => {
    expect(daysUntil('2026-06-10T12:00:00Z', now)).toBe(0)
    expect(daysUntil('2026-06-11T12:00:00Z', now)).toBe(1)
    expect(daysUntil('2026-07-10T12:00:00Z', now)).toBe(30)
  })

  it('is negative for past dates', () => {
    expect(daysUntil('2026-06-07T12:00:00Z', now)).toBe(-3)
  })
})

describe('todayInputValue', () => {
  it('formats the local date as YYYY-MM-DD', () => {
    expect(todayInputValue(new Date(2026, 0, 5, 8, 0))).toBe('2026-01-05')
  })
})

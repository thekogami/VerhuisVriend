/**
 * Calendar dates (move day, task due date) travel as ISO-8601 timestamps at 12:00 UTC.
 * Noon keeps the same calendar day in every timezone from UTC-11 to UTC+11, and the
 * format has no fractional seconds, which Foundation's `.iso8601` decoder rejects.
 */
export function toApiDate(day: string): string {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) {
    throw new Error(`Expected YYYY-MM-DD, got "${day}"`)
  }
  return `${day}T12:00:00Z`
}

/** Inverse of `toApiDate`: an API timestamp → `YYYY-MM-DD` for `<input type="date">`. */
export function fromApiDate(iso?: string | null): string {
  if (!iso) return ''
  return iso.slice(0, 10)
}

/** Today's date as `YYYY-MM-DD` in the user's local timezone. */
export function todayInputValue(now = new Date()): string {
  const offset = now.getTimezoneOffset() * 60_000
  return new Date(now.getTime() - offset).toISOString().slice(0, 10)
}

/** Whole days between today (local) and the given calendar date; negative if in the past. */
export function daysUntil(iso: string, now = new Date()): number {
  const target = Date.UTC(+iso.slice(0, 4), +iso.slice(5, 7) - 1, +iso.slice(8, 10))
  const today = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())
  return Math.round((target - today) / 86_400_000)
}

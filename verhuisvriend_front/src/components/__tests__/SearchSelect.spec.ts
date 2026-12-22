import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import SearchSelect, { type SearchOption } from '../SearchSelect.vue'

const OPTIONS: SearchOption[] = [
  { id: 'a', label: 'Lombok', detail: 'Utrecht' },
  { id: 'b', label: 'Overvecht', detail: 'Utrecht' },
]

function mountPicker(modelValue = '') {
  const search = vi.fn(async () => OPTIONS)
  const resolve = vi.fn(async (id: string) => OPTIONS.find((o) => o.id === id) ?? null)
  const wrapper = mount(SearchSelect, {
    props: { id: 'pick', search, resolve, modelValue },
    global: { mocks: { $t: (key: string) => key } },
  })
  return { wrapper, search, resolve }
}

describe('SearchSelect', () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it('debounces the search and lists the results', async () => {
    const { wrapper, search } = mountPicker()
    const input = wrapper.get('input')
    await input.setValue('lom')
    await input.setValue('lomb')
    expect(search).not.toHaveBeenCalled()

    vi.advanceTimersByTime(300)
    await flushPromises()

    expect(search).toHaveBeenCalledTimes(1)
    expect(search).toHaveBeenCalledWith('lomb')
    expect(wrapper.findAll('[role="option"]')).toHaveLength(2)
    expect(input.attributes('aria-expanded')).toBe('true')
  })

  it('selects with the keyboard and emits the id', async () => {
    const { wrapper } = mountPicker()
    const input = wrapper.get('input')
    await input.setValue('u')
    vi.advanceTimersByTime(300)
    await flushPromises()

    await input.trigger('keydown', { key: 'ArrowDown' })
    expect(input.attributes('aria-activedescendant')).toBe('pick-option-1')
    await input.trigger('keydown', { key: 'Enter' })

    expect(wrapper.emitted('update:modelValue')?.at(-1)).toEqual(['b'])
    expect(wrapper.text()).toContain('Overvecht')
    expect(wrapper.find('input').exists()).toBe(false)
  })

  it('resolves an initial id and can be cleared', async () => {
    const { wrapper, resolve } = mountPicker('a')
    await flushPromises()

    expect(resolve).toHaveBeenCalledWith('a')
    expect(wrapper.text()).toContain('Lombok')

    await wrapper.get('button').trigger('click')
    expect(wrapper.emitted('update:modelValue')?.at(-1)).toEqual([''])
    expect(wrapper.find('input').exists()).toBe(true)
  })

  it('ignores results from an outdated request', async () => {
    let release: (value: SearchOption[]) => void = () => {}
    const slow = new Promise<SearchOption[]>((r) => (release = r))
    const search = vi
      .fn<(term: string) => Promise<SearchOption[]>>()
      .mockReturnValueOnce(slow)
      .mockResolvedValueOnce([OPTIONS[1]!])
    const wrapper = mount(SearchSelect, {
      props: { id: 'pick', search, resolve: async () => null },
      global: { mocks: { $t: (key: string) => key } },
    })
    const input = wrapper.get('input')

    await input.setValue('l')
    vi.advanceTimersByTime(300)
    await input.setValue('ov')
    vi.advanceTimersByTime(300)
    await flushPromises()
    release(OPTIONS)
    await flushPromises()

    const labels = wrapper.findAll('[role="option"]').map((li) => li.text())
    expect(labels).toHaveLength(1)
    expect(labels[0]).toContain('Overvecht')
  })
})

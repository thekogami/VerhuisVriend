<script setup lang="ts">
import { onMounted, ref, watch } from 'vue'

export interface SearchOption {
  id: string
  label: string
  detail?: string
}

/**
 * Accessible search-as-you-type picker for large server-side lists (combobox pattern).
 * `v-model` holds the selected id ('' when nothing is selected).
 */
const props = defineProps<{
  id: string
  placeholder?: string
  search: (term: string) => Promise<SearchOption[]>
  resolve: (id: string) => Promise<SearchOption | null>
}>()
const model = defineModel<string>({ default: '' })

const term = ref('')
const selected = ref<SearchOption | null>(null)
const options = ref<SearchOption[]>([])
const open = ref(false)
const active = ref(-1)
let timer: number | undefined
let requestId = 0

async function runSearch() {
  const current = ++requestId
  try {
    const result = await props.search(term.value.trim())
    if (current === requestId) {
      options.value = result
      active.value = result.length ? 0 : -1
    }
  } catch {
    if (current === requestId) options.value = []
  }
}

function onInput() {
  open.value = true
  window.clearTimeout(timer)
  timer = window.setTimeout(runSearch, 250)
}

function choose(option: SearchOption) {
  selected.value = option
  model.value = option.id
  term.value = ''
  open.value = false
}

function clear() {
  selected.value = null
  model.value = ''
}

function onKeydown(event: KeyboardEvent) {
  if (!open.value && (event.key === 'ArrowDown' || event.key === 'ArrowUp')) {
    open.value = true
    void runSearch()
    return
  }
  if (event.key === 'ArrowDown') {
    event.preventDefault()
    active.value = Math.min(active.value + 1, options.value.length - 1)
  } else if (event.key === 'ArrowUp') {
    event.preventDefault()
    active.value = Math.max(active.value - 1, 0)
  } else if (event.key === 'Enter' && open.value && options.value[active.value]) {
    event.preventDefault()
    choose(options.value[active.value]!)
  } else if (event.key === 'Escape') {
    open.value = false
  }
}

function onBlur() {
  // Delay so a click on an option registers before the list closes.
  window.setTimeout(() => (open.value = false), 150)
}

async function syncFromModel(id: string) {
  if (!id) {
    selected.value = null
    return
  }
  if (selected.value?.id === id) return
  selected.value = await props.resolve(id).catch(() => null)
}

watch(model, syncFromModel)
onMounted(() => syncFromModel(model.value))
</script>

<template>
  <div class="search-select">
    <div v-if="selected" class="selected">
      <span>
        <strong>{{ selected.label }}</strong>
        <span v-if="selected.detail" class="text-muted"> · {{ selected.detail }}</span>
      </span>
      <button type="button" class="btn btn-ghost btn-sm" @click="clear">{{ $t('common.change') }}</button>
    </div>
    <template v-else>
      <input
        :id="id"
        v-model="term"
        class="input"
        type="search"
        role="combobox"
        autocomplete="off"
        maxlength="100"
        :placeholder="placeholder"
        :aria-expanded="open"
        :aria-controls="`${id}-listbox`"
        :aria-activedescendant="active >= 0 ? `${id}-option-${active}` : undefined"
        @input="onInput"
        @focus="onInput"
        @keydown="onKeydown"
        @blur="onBlur"
      />
      <ul v-if="open && options.length" :id="`${id}-listbox`" class="options" role="listbox">
        <li
          v-for="(option, index) in options"
          :id="`${id}-option-${index}`"
          :key="option.id"
          role="option"
          :aria-selected="index === active"
          :class="{ active: index === active }"
          @mousedown.prevent="choose(option)"
        >
          <strong>{{ option.label }}</strong>
          <span v-if="option.detail" class="text-muted text-small"> · {{ option.detail }}</span>
        </li>
      </ul>
    </template>
  </div>
</template>

<style scoped>
.search-select {
  position: relative;
}

.selected {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-sm);
  min-height: 44px;
  padding: var(--space-2xs) var(--space-2xs) var(--space-2xs) var(--space-sm);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-md);
  background: var(--color-surface);
}

.options {
  position: absolute;
  z-index: 20;
  top: calc(100% + 4px);
  left: 0;
  right: 0;
  max-height: 260px;
  overflow-y: auto;
  margin: 0;
  padding: var(--space-2xs);
  list-style: none;
  background: var(--color-surface-raised);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-md);
  box-shadow: 0 12px 32px var(--color-shadow);
}

.options li {
  padding: var(--space-xs) var(--space-sm);
  border-radius: var(--radius-sm);
  cursor: pointer;
}

.options li.active,
.options li:hover {
  background: var(--color-primary-soft);
}
</style>

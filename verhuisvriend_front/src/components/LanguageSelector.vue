<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { setLocale } from '@/i18n'
import { useAuthStore } from '@/stores/auth'
import { accountApi } from '@/services/api'

const { locale, t } = useI18n()
const auth = useAuthStore()
const isOpen = ref(false)
const root = ref<HTMLElement | null>(null)

const languages = [
  { code: 'en', name: 'English' },
  { code: 'nl', name: 'Nederlands' },
  { code: 'pt', name: 'Português' },
  { code: 'es', name: 'Español' },
  { code: 'de', name: 'Deutsch' },
  { code: 'fr', name: 'Français' },
]

const current = computed(() => languages.find((l) => l.code === locale.value) ?? languages[0]!)

function choose(code: string) {
  setLocale(code)
  isOpen.value = false
  // Remember the preference on the account too (best effort).
  if (auth.isAuthenticated) {
    accountApi.update({ preferredLocale: code }).then(auth.setUser).catch(() => {})
  }
}

function onDocumentClick(event: MouseEvent) {
  if (root.value && !root.value.contains(event.target as Node)) isOpen.value = false
}

function onKeydown(event: KeyboardEvent) {
  if (event.key === 'Escape') isOpen.value = false
}

onMounted(() => {
  document.addEventListener('click', onDocumentClick)
  document.addEventListener('keydown', onKeydown)
})
onBeforeUnmount(() => {
  document.removeEventListener('click', onDocumentClick)
  document.removeEventListener('keydown', onKeydown)
})
</script>

<template>
  <div ref="root" class="language-selector">
    <button
      type="button"
      class="language-button"
      :aria-label="t('nav.language')"
      aria-haspopup="listbox"
      :aria-expanded="isOpen"
      @click="isOpen = !isOpen"
    >
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
        <circle cx="12" cy="12" r="10" />
        <path d="M2 12h20M12 2a15 15 0 0 1 0 20M12 2a15 15 0 0 0 0 20" />
      </svg>
      <span>{{ current.code.toUpperCase() }}</span>
    </button>

    <Transition name="dropdown">
      <ul v-if="isOpen" class="language-dropdown" role="listbox" :aria-label="t('nav.language')">
        <li v-for="lang in languages" :key="lang.code">
          <button
            type="button"
            role="option"
            :aria-selected="lang.code === locale"
            :class="{ selected: lang.code === locale }"
            :lang="lang.code"
            @click="choose(lang.code)"
          >
            {{ lang.name }}
          </button>
        </li>
      </ul>
    </Transition>
  </div>
</template>

<style scoped>
.language-selector {
  position: relative;
}

.language-button {
  display: flex;
  align-items: center;
  gap: var(--space-2xs);
  padding: 0.35rem 0.6rem;
  background: transparent;
  border: 1px solid var(--color-border);
  border-radius: var(--radius-full);
  color: var(--color-text-soft);
  font-size: var(--font-size-xs);
  font-weight: var(--font-weight-semibold);
  cursor: pointer;
}

.language-button:hover {
  color: var(--color-text);
  border-color: var(--color-border-hover);
}

.language-dropdown {
  position: absolute;
  top: calc(100% + 6px);
  right: 0;
  min-width: 160px;
  list-style: none;
  padding: var(--space-2xs);
  background: var(--color-surface);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-lg);
  box-shadow: 0 10px 30px var(--color-shadow);
  z-index: 1100;
}

.language-dropdown button {
  width: 100%;
  padding: var(--space-xs) var(--space-sm);
  background: transparent;
  border: none;
  border-radius: var(--radius-md);
  text-align: left;
  font-size: var(--font-size-sm);
  cursor: pointer;
}

.language-dropdown button:hover {
  background: var(--color-surface-raised);
}

.language-dropdown button.selected {
  color: var(--color-primary-hover);
}

.dropdown-enter-active,
.dropdown-leave-active {
  transition: opacity var(--transition-fast), transform var(--transition-fast);
}

.dropdown-enter-from,
.dropdown-leave-to {
  opacity: 0;
  transform: translateY(-4px);
}
</style>

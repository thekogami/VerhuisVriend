<script setup lang="ts">
/**
 * Renders the loading / error / empty states of an async view consistently,
 * and the default slot once data is available.
 */
defineProps<{
  loading: boolean
  error?: string | null
  empty?: boolean
  emptyText?: string
}>()

defineEmits<{ retry: [] }>()
</script>

<template>
  <div v-if="loading" class="state" role="status" aria-live="polite">
    <div class="spinner" />
    <p>{{ $t('common.loading') }}</p>
  </div>
  <div v-else-if="error" class="state" role="alert">
    <p class="error">{{ error }}</p>
    <button type="button" class="btn btn-secondary" @click="$emit('retry')">{{ $t('common.tryAgain') }}</button>
  </div>
  <div v-else-if="empty" class="state">
    <p>{{ emptyText }}</p>
    <slot name="empty" />
  </div>
  <slot v-else />
</template>

<style scoped>
.state {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-md);
  padding: var(--space-3xl) var(--space-md);
  text-align: center;
}

.error {
  color: var(--color-error);
}
</style>

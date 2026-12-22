<script setup lang="ts">
defineProps<{ page: number; pageCount: number }>()
defineEmits<{ change: [page: number] }>()
</script>

<template>
  <nav v-if="pageCount > 1" class="pagination" aria-label="Pagination">
    <button type="button" class="btn btn-ghost btn-sm" :disabled="page <= 1" @click="$emit('change', page - 1)">
      ← {{ $t('common.previous') }}
    </button>
    <span class="text-small text-muted">{{ $t('common.pageOf', { page, total: pageCount }) }}</span>
    <button type="button" class="btn btn-ghost btn-sm" :disabled="page >= pageCount" @click="$emit('change', page + 1)">
      {{ $t('common.next') }} →
    </button>
  </nav>
</template>

<style scoped>
.pagination {
  display: flex;
  justify-content: center;
  align-items: center;
  gap: var(--space-md);
  margin-top: var(--space-xl);
}
</style>

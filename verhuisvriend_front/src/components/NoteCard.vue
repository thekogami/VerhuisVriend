<script setup lang="ts">
import type { Note } from '@/services/api'
import { useFormat } from '@/composables/useFormat'

defineProps<{ note: Note; moveTitle?: string }>()
defineEmits<{ edit: [note: Note]; remove: [note: Note]; togglePin: [note: Note] }>()
const { date } = useFormat()
</script>

<template>
  <article class="card note" :class="{ pinned: note.isPinned }">
    <header class="row">
      <h3 class="title">{{ note.title }}</h3>
      <span class="spacer" />
      <span class="badge">{{ $t(`notes.categories.${note.category}`) }}</span>
    </header>
    <p class="content">{{ note.content }}</p>
    <footer class="row text-small text-muted">
      <span>{{ date(note.updatedAt ?? note.createdAt) }}</span>
      <span v-if="moveTitle" class="badge badge-primary">{{ moveTitle }}</span>
      <span class="spacer" />
      <button type="button" class="icon-btn" :aria-label="note.isPinned ? $t('notes.unpin') : $t('notes.pin')" :title="note.isPinned ? $t('notes.unpin') : $t('notes.pin')" @click="$emit('togglePin', note)">
        {{ note.isPinned ? '📌' : '📍' }}
      </button>
      <button type="button" class="icon-btn" :aria-label="$t('common.edit')" :title="$t('common.edit')" @click="$emit('edit', note)">✏️</button>
      <button type="button" class="icon-btn" :aria-label="$t('common.delete')" :title="$t('common.delete')" @click="$emit('remove', note)">🗑️</button>
    </footer>
  </article>
</template>

<style scoped>
.note {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}

.pinned {
  border-color: rgba(10, 132, 255, 0.5);
}

.title {
  font-size: var(--font-size-base);
}

.content {
  font-size: var(--font-size-sm);
  white-space: pre-wrap;
  overflow-wrap: anywhere;
  display: -webkit-box;
  -webkit-line-clamp: 6;
  line-clamp: 6;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
</style>

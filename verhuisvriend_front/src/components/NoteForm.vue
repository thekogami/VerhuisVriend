<script setup lang="ts">
import { reactive } from 'vue'
import { NOTE_CATEGORIES, type Move, type Note, type NoteInput } from '@/services/api'

const props = defineProps<{ initial?: Note | null; moves?: Move[]; fixedMoveID?: string; submitting?: boolean }>()
const emit = defineEmits<{ submit: [input: NoteInput]; cancel: [] }>()

const form = reactive({
  title: props.initial?.title ?? '',
  content: props.initial?.content ?? '',
  category: props.initial?.category ?? 'general',
  isPinned: props.initial?.isPinned ?? false,
  moveID: props.fixedMoveID ?? props.initial?.moveID ?? '',
})

function submit() {
  emit('submit', {
    title: form.title.trim(),
    content: form.content.trim(),
    category: form.category,
    isPinned: form.isPinned,
    moveID: form.moveID || null,
  })
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <label for="note-title">{{ $t('notes.title') }}</label>
      <input id="note-title" v-model="form.title" class="input" required maxlength="200" />
    </div>
    <div class="field">
      <label for="note-content">{{ $t('notes.content') }}</label>
      <textarea id="note-content" v-model="form.content" class="input" required maxlength="10000" rows="6" />
    </div>
    <div class="form-row">
      <div class="field">
        <label for="note-category">{{ $t('notes.category') }}</label>
        <select id="note-category" v-model="form.category" class="input">
          <option v-for="c in NOTE_CATEGORIES" :key="c" :value="c">{{ $t(`notes.categories.${c}`) }}</option>
        </select>
      </div>
      <div v-if="!fixedMoveID && moves?.length" class="field">
        <label for="note-move">{{ $t('notes.move') }}</label>
        <select id="note-move" v-model="form.moveID" class="input">
          <option value="">{{ $t('notes.noMove') }}</option>
          <option v-for="m in moves" :key="m.id" :value="m.id">{{ m.title }}</option>
        </select>
      </div>
    </div>
    <label class="checkbox">
      <input v-model="form.isPinned" type="checkbox" />
      {{ $t('notes.pinned') }}
    </label>
    <div class="row">
      <span class="spacer" />
      <button type="button" class="btn btn-ghost" @click="emit('cancel')">{{ $t('common.cancel') }}</button>
      <button type="submit" class="btn btn-primary" :disabled="submitting">
        {{ submitting ? $t('common.saving') : $t('common.save') }}
      </button>
    </div>
  </form>
</template>

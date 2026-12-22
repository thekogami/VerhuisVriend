<script setup lang="ts">
import { reactive } from 'vue'
import { TASK_CATEGORIES, TASK_PRIORITIES, type MoveTask, type TaskInput } from '@/services/api'
import { fromApiDate, toApiDate } from '@/utils/dates'

const props = defineProps<{ initial?: MoveTask | null; submitting?: boolean }>()
const emit = defineEmits<{ submit: [input: TaskInput]; cancel: [] }>()

const form = reactive({
  title: props.initial?.title ?? '',
  description: props.initial?.description ?? '',
  category: props.initial?.category ?? 'other',
  priority: props.initial?.priority ?? 'medium',
  dueDate: fromApiDate(props.initial?.dueDate),
})

function submit() {
  emit('submit', {
    title: form.title.trim(),
    description: form.description.trim() || null,
    category: form.category,
    priority: form.priority,
    dueDate: form.dueDate ? toApiDate(form.dueDate) : null,
    isCompleted: props.initial?.isCompleted,
  })
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <label for="task-title">{{ $t('move.task.title') }}</label>
      <input id="task-title" v-model="form.title" class="input" required maxlength="200" />
    </div>
    <div class="field">
      <label for="task-description">{{ $t('move.task.description') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
      <textarea id="task-description" v-model="form.description" class="input" maxlength="2000" rows="3" />
    </div>
    <div class="form-row">
      <div class="field">
        <label for="task-category">{{ $t('move.task.category') }}</label>
        <select id="task-category" v-model="form.category" class="input">
          <option v-for="c in TASK_CATEGORIES" :key="c" :value="c">{{ $t(`move.categories.${c}`) }}</option>
        </select>
      </div>
      <div class="field">
        <label for="task-priority">{{ $t('move.task.priority') }}</label>
        <select id="task-priority" v-model="form.priority" class="input">
          <option v-for="p in TASK_PRIORITIES" :key="p" :value="p">{{ $t(`move.priorities.${p}`) }}</option>
        </select>
      </div>
      <div class="field">
        <label for="task-due">{{ $t('move.task.dueDate') }}</label>
        <input id="task-due" v-model="form.dueDate" class="input" type="date" max="2100-12-31" />
      </div>
    </div>
    <div class="row">
      <span class="spacer" />
      <button type="button" class="btn btn-ghost" @click="emit('cancel')">{{ $t('common.cancel') }}</button>
      <button type="submit" class="btn btn-primary" :disabled="submitting">
        {{ submitting ? $t('common.saving') : $t('common.save') }}
      </button>
    </div>
  </form>
</template>

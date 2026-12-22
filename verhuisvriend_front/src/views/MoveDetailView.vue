<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { RouterLink, useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { moveApi, noteApi, type MoveDetail, type MoveInput, type MoveTask, type Note, type NoteInput, type TaskInput } from '@/services/api'
import { getErrorMessage, getErrorStatus } from '@/services/http'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import { daysUntil } from '@/utils/dates'
import AsyncState from '@/components/AsyncState.vue'
import BaseModal from '@/components/BaseModal.vue'
import MoveForm from '@/components/MoveForm.vue'
import TaskForm from '@/components/TaskForm.vue'
import NoteForm from '@/components/NoteForm.vue'
import NoteCard from '@/components/NoteCard.vue'

const props = defineProps<{ id: string }>()
const router = useRouter()
const toast = useToastStore()
const { t } = useI18n()
const { currency, date, percent } = useFormat()

const detail = ref<MoveDetail | null>(null)
const notes = ref<Note[]>([])
const loading = ref(true)
const error = ref<string | null>(null)
const filter = ref<'all' | 'open' | 'done'>('all')
const busyTaskIds = ref(new Set<string>())

const editingMove = ref(false)
const taskModal = ref<{ open: boolean; task: MoveTask | null }>({ open: false, task: null })
const noteModal = ref<{ open: boolean; note: Note | null }>({ open: false, note: null })
const submitting = ref(false)

const move = computed(() => detail.value?.move ?? null)
const tasks = computed(() => detail.value?.tasks ?? [])
const visibleTasks = computed(() =>
  tasks.value.filter((task) => (filter.value === 'all' ? true : filter.value === 'done' ? task.isCompleted : !task.isCompleted)),
)
const days = computed(() => (move.value ? daysUntil(move.value.moveDate) : 0))

const isOverdue = (task: MoveTask) => !task.isCompleted && !!task.dueDate && daysUntil(task.dueDate) < 0

/** Recomputes progress locally after task changes, avoiding a full reload. */
function syncProgress() {
  if (!detail.value) return
  const done = detail.value.tasks.filter((task) => task.isCompleted).length
  const total = detail.value.tasks.length
  detail.value.move = { ...detail.value.move, taskCount: total, completedTaskCount: done, progress: total ? done / total : 0 }
}

async function load() {
  loading.value = true
  error.value = null
  try {
    const [d, n] = await Promise.all([moveApi.get(props.id), noteApi.list({ moveID: props.id })])
    detail.value = d
    notes.value = n
    document.title = `${d.move.title} · VerhuisVriend`
  } catch (err) {
    detail.value = null
    error.value = getErrorStatus(err) === 404 ? t('move.notFound') : getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

async function toggleTask(task: MoveTask) {
  if (busyTaskIds.value.has(task.id)) return
  busyTaskIds.value.add(task.id)
  const previous = task.isCompleted
  task.isCompleted = !previous // optimistic
  syncProgress()
  try {
    Object.assign(task, await moveApi.setTaskCompletion(props.id, task.id, task.isCompleted))
  } catch (err) {
    task.isCompleted = previous
    toast.error(getErrorMessage(err))
  } finally {
    syncProgress()
    busyTaskIds.value.delete(task.id)
  }
}

async function saveTask(input: TaskInput) {
  if (!detail.value) return
  submitting.value = true
  try {
    const existing = taskModal.value.task
    if (existing) {
      const updated = await moveApi.updateTask(props.id, existing.id, input)
      detail.value.tasks = detail.value.tasks.map((task) => (task.id === updated.id ? updated : task))
    } else {
      detail.value.tasks = [...detail.value.tasks, await moveApi.createTask(props.id, input)]
    }
    syncProgress()
    toast.success(t('move.task.saved'))
    taskModal.value = { open: false, task: null }
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}

async function removeTask(task: MoveTask) {
  if (!detail.value || !confirm(t('common.confirmDelete'))) return
  try {
    await moveApi.removeTask(props.id, task.id)
    detail.value.tasks = detail.value.tasks.filter((x) => x.id !== task.id)
    syncProgress()
    toast.success(t('move.task.deleted'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  }
}

async function saveMove(input: MoveInput) {
  submitting.value = true
  try {
    await moveApi.update(props.id, input)
    await load()
    editingMove.value = false
    toast.success(t('move.updated'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}

async function deleteMove() {
  if (!confirm(t('move.deleteConfirm'))) return
  try {
    await moveApi.remove(props.id)
    toast.success(t('move.deleted'))
    router.push('/plan')
  } catch (err) {
    toast.error(getErrorMessage(err))
  }
}

async function saveNote(input: NoteInput) {
  submitting.value = true
  try {
    const existing = noteModal.value.note
    const saved = existing ? await noteApi.update(existing.id, input) : await noteApi.create(input)
    notes.value = existing ? notes.value.map((n) => (n.id === saved.id ? saved : n)) : [saved, ...notes.value]
    toast.success(t('notes.saved'))
    noteModal.value = { open: false, note: null }
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}

async function togglePin(note: Note) {
  try {
    const saved = await noteApi.update(note.id, { ...note, isPinned: !note.isPinned })
    notes.value = notes.value.map((n) => (n.id === saved.id ? saved : n)).sort((a, b) => Number(b.isPinned) - Number(a.isPinned))
  } catch (err) {
    toast.error(getErrorMessage(err))
  }
}

async function removeNote(note: Note) {
  if (!confirm(t('common.confirmDelete'))) return
  try {
    await noteApi.remove(note.id)
    notes.value = notes.value.filter((n) => n.id !== note.id)
    toast.success(t('notes.deleted'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  }
}

watch(() => props.id, load, { immediate: true })
</script>

<template>
  <div class="container section">
    <RouterLink to="/plan" class="btn btn-ghost btn-sm">← {{ $t('move.backToPlans') }}</RouterLink>

    <AsyncState :loading="loading" :error="error" @retry="load">
      <div v-if="detail && move" class="layout">
        <div class="stack">
          <header class="stack header">
            <div class="row">
              <h1>{{ move.title }}</h1>
              <span class="badge badge-primary">{{ $t(`plan.status.${move.status}`) }}</span>
            </div>
            <p>{{ move.fromLocation }} → {{ move.toLocation }}</p>
            <p class="text-small">
              📅 {{ date(move.moveDate, 'long') }} ·
              {{ days >= 0 ? $t('dashboard.daysLeft', days) : $t('dashboard.daysAgo', -days) }}
            </p>
          </header>

          <section class="card stack">
            <div class="row">
              <h2 class="panel-title">{{ $t('move.checklist') }}</h2>
              <span class="spacer" />
              <div class="segmented" role="group">
                <button v-for="f in ['all', 'open', 'done'] as const" :key="f" type="button" :class="{ active: filter === f }" :aria-pressed="filter === f" @click="filter = f">
                  {{ $t(`move.filter${f.charAt(0).toUpperCase()}${f.slice(1)}`) }}
                </button>
              </div>
              <button type="button" class="btn btn-primary btn-sm" @click="taskModal = { open: true, task: null }">+ {{ $t('move.addTask') }}</button>
            </div>

            <p v-if="!visibleTasks.length" class="text-muted">{{ $t('move.noTasks') }}</p>
            <ul class="tasks">
              <li v-for="task in visibleTasks" :key="task.id" class="task" :class="{ done: task.isCompleted }">
                <input
                  :id="`task-${task.id}`"
                  type="checkbox"
                  class="task-check"
                  :checked="task.isCompleted"
                  :disabled="busyTaskIds.has(task.id)"
                  :aria-label="task.isCompleted ? $t('move.task.markOpen') : $t('move.task.markDone')"
                  @change="toggleTask(task)"
                />
                <div class="task-body">
                  <label :for="`task-${task.id}`" class="task-title">{{ task.title }}</label>
                  <p v-if="task.description" class="text-small">{{ task.description }}</p>
                  <div class="row task-meta">
                    <span class="badge">{{ $t(`move.categories.${task.category}`) }}</span>
                    <span v-if="task.priority === 'high'" class="badge badge-error">{{ $t('move.priorities.high') }}</span>
                    <span v-if="task.dueDate" class="text-small" :class="isOverdue(task) ? 'overdue' : 'text-muted'">
                      {{ isOverdue(task) ? `⚠️ ${$t('move.overdue')} · ` : '' }}{{ $t('move.due', { date: date(task.dueDate) }) }}
                    </span>
                  </div>
                </div>
                <div class="task-actions">
                  <button type="button" class="icon-btn" :aria-label="$t('common.edit')" @click="taskModal = { open: true, task }">✏️</button>
                  <button type="button" class="icon-btn" :aria-label="$t('common.delete')" @click="removeTask(task)">🗑️</button>
                </div>
              </li>
            </ul>
          </section>

          <section class="stack">
            <div class="row">
              <h2 class="panel-title">{{ $t('move.notes') }}</h2>
              <span class="spacer" />
              <button type="button" class="btn btn-secondary btn-sm" @click="noteModal = { open: true, note: null }">+ {{ $t('dashboard.newNote') }}</button>
            </div>
            <p v-if="!notes.length" class="text-muted">{{ $t('dashboard.noNotes') }}</p>
            <div class="grid grid-2">
              <NoteCard v-for="note in notes" :key="note.id" :note="note" @edit="noteModal = { open: true, note: $event }" @remove="removeNote" @toggle-pin="togglePin" />
            </div>
          </section>
        </div>

        <aside class="stack">
          <div class="card stack">
            <h2 class="panel-title">{{ $t('move.progress') }}</h2>
            <p class="big">{{ percent(move.progress) }}</p>
            <div class="progress"><div class="progress-bar" :style="{ width: `${move.progress * 100}%` }" /></div>
            <p class="text-small text-muted">{{ $t('plan.tasksDone', { done: move.completedTaskCount, total: move.taskCount }) }}</p>
          </div>
          <div class="card stack">
            <p v-if="move.budget != null"><span class="text-muted text-small">{{ $t('move.budget') }}</span><br /><strong>{{ currency(move.budget) }}</strong></p>
            <p v-if="detail.neighborhood">
              <span class="text-muted text-small">{{ $t('move.neighborhood') }}</span><br />
              <RouterLink :to="`/neighborhoods/${detail.neighborhood.id}`">{{ detail.neighborhood.name }}, {{ detail.neighborhood.municipality }}</RouterLink>
            </p>
            <p v-if="detail.company">
              <span class="text-muted text-small">{{ $t('move.company') }}</span><br />
              <RouterLink :to="`/companies/${detail.company.id}`">{{ detail.company.name }}</RouterLink>
            </p>
            <button type="button" class="btn btn-secondary btn-block" @click="editingMove = true">{{ $t('move.editMove') }}</button>
            <button type="button" class="btn btn-danger btn-block" @click="deleteMove">{{ $t('move.deleteMove') }}</button>
          </div>
        </aside>
      </div>
    </AsyncState>

    <BaseModal :open="editingMove" :title="$t('move.editMove')" @close="editingMove = false">
      <MoveForm v-if="editingMove && move" :initial="move" :submitting="submitting" @submit="saveMove" @cancel="editingMove = false" />
    </BaseModal>

    <BaseModal :open="taskModal.open" :title="taskModal.task ? $t('move.task.editTitle') : $t('move.task.newTitle')" @close="taskModal = { open: false, task: null }">
      <TaskForm v-if="taskModal.open" :key="taskModal.task?.id ?? 'new'" :initial="taskModal.task" :submitting="submitting" @submit="saveTask" @cancel="taskModal = { open: false, task: null }" />
    </BaseModal>

    <BaseModal :open="noteModal.open" :title="noteModal.note ? $t('notes.editTitle') : $t('notes.newTitle')" @close="noteModal = { open: false, note: null }">
      <NoteForm v-if="noteModal.open" :key="noteModal.note?.id ?? 'new'" :initial="noteModal.note" :fixed-move-id="props.id" :submitting="submitting" @submit="saveNote" @cancel="noteModal = { open: false, note: null }" />
    </BaseModal>
  </div>
</template>

<style scoped>
.layout {
  display: grid;
  gap: var(--space-xl);
  margin-top: var(--space-lg);
}

.header {
  gap: var(--space-2xs);
}

.big {
  font-size: var(--font-size-4xl);
  font-weight: var(--font-weight-bold);
  color: var(--color-text);
  line-height: 1;
}

.segmented {
  display: inline-flex;
  padding: 2px;
  background: var(--color-background-soft);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-full);
}

.segmented button {
  padding: 0.3rem 0.8rem;
  border: none;
  background: transparent;
  border-radius: var(--radius-full);
  font-size: var(--font-size-xs);
  color: var(--color-text-soft);
  cursor: pointer;
}

.segmented button.active {
  background: var(--color-surface-raised);
  color: var(--color-text);
}

.tasks {
  list-style: none;
  display: flex;
  flex-direction: column;
}

.task {
  display: flex;
  align-items: flex-start;
  gap: var(--space-sm);
  padding: var(--space-sm) 0;
  border-top: 1px solid var(--color-border);
}

.task-check {
  width: 20px;
  height: 20px;
  margin-top: 3px;
  flex-shrink: 0;
  accent-color: var(--color-success);
  cursor: pointer;
}

.task-body {
  flex: 1;
  min-width: 0;
}

.task-title {
  font-weight: var(--font-weight-medium);
  cursor: pointer;
}

.task.done .task-title {
  text-decoration: line-through;
  color: var(--color-text-mute);
}

.task-meta {
  margin-top: var(--space-2xs);
  gap: var(--space-xs);
}

.overdue {
  color: var(--color-error);
}

.task-actions {
  display: flex;
  opacity: 0.6;
}

.task:hover .task-actions,
.task:focus-within .task-actions {
  opacity: 1;
}

@media (min-width: 960px) {
  .layout {
    grid-template-columns: 2fr 1fr;
    align-items: start;
  }

  aside {
    position: sticky;
    top: 88px;
  }
}
</style>

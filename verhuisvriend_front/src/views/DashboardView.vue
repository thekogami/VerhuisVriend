<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { RouterLink } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { dashboardApi, moveApi, noteApi, NOTE_CATEGORIES, type Dashboard, type Move, type Note, type NoteCategory, type NoteInput } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import { daysUntil } from '@/utils/dates'
import AsyncState from '@/components/AsyncState.vue'
import BaseModal from '@/components/BaseModal.vue'
import MoveSummaryCard from '@/components/MoveSummaryCard.vue'
import NoteCard from '@/components/NoteCard.vue'
import NoteForm from '@/components/NoteForm.vue'

const auth = useAuthStore()
const toast = useToastStore()
const { t } = useI18n()
const { date } = useFormat()

const dashboard = ref<Dashboard | null>(null)
const moves = ref<Move[]>([])
const notes = ref<Note[]>([])
const loading = ref(true)
const error = ref<string | null>(null)

const noteSearch = ref('')
const noteCategory = ref<NoteCategory | ''>('')
const noteModal = ref<{ open: boolean; note: Note | null }>({ open: false, note: null })
const submitting = ref(false)

const moveTitles = computed(() => Object.fromEntries(moves.value.map((m) => [m.id, m.title])))

async function loadNotes() {
  notes.value = await noteApi.list({ q: noteSearch.value.trim() || undefined, category: noteCategory.value || undefined })
}

async function load() {
  loading.value = true
  error.value = null
  try {
    const [d, m] = await Promise.all([dashboardApi.get(), moveApi.list(), loadNotes()])
    dashboard.value = d
    moves.value = m
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

let debounce: number | undefined
watch([noteSearch, noteCategory], () => {
  window.clearTimeout(debounce)
  debounce = window.setTimeout(() => loadNotes().catch((err) => toast.error(getErrorMessage(err))), 250)
})

async function saveNote(input: NoteInput) {
  submitting.value = true
  try {
    const existing = noteModal.value.note
    if (existing) await noteApi.update(existing.id, input)
    else await noteApi.create(input)
    toast.success(t('notes.saved'))
    noteModal.value = { open: false, note: null }
    await loadNotes()
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}

async function togglePin(note: Note) {
  try {
    await noteApi.update(note.id, { ...note, isPinned: !note.isPinned })
    await loadNotes()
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

onMounted(load)
</script>

<template>
  <div>
    <section class="dashboard-header">
      <div class="container">
        <h1>{{ $t('dashboard.welcome', { name: auth.user?.name?.split(' ')[0] ?? '' }) }}</h1>
        <p>{{ $t('dashboard.subtitle') }}</p>
      </div>
    </section>

    <div class="container section">
      <AsyncState :loading="loading" :error="error" @retry="load">
        <div v-if="dashboard" class="stack">
          <div class="stats">
            <div class="card stat">
              <span class="stat-value">{{ dashboard.activeMoveCount }}</span>
              <span class="stat-label">{{ $t('dashboard.stats.moves') }}</span>
            </div>
            <div class="card stat">
              <span class="stat-value">{{ dashboard.completedTaskCount }}<small>/{{ dashboard.taskCount }}</small></span>
              <span class="stat-label">{{ $t('dashboard.stats.tasks') }}</span>
            </div>
            <div class="card stat" :class="{ warn: dashboard.overdueTaskCount > 0 }">
              <span class="stat-value">{{ dashboard.overdueTaskCount }}</span>
              <span class="stat-label">{{ $t('dashboard.stats.overdue') }}</span>
            </div>
            <div class="card stat">
              <span class="stat-value">{{ dashboard.noteCount }}</span>
              <span class="stat-label">{{ $t('dashboard.stats.notes') }}</span>
            </div>
          </div>

          <div class="columns">
            <section class="stack">
              <h2 class="panel-title">{{ $t('dashboard.nextMove') }}</h2>
              <MoveSummaryCard v-if="dashboard.nextMove" :move="dashboard.nextMove" />
              <div v-else class="card empty">
                <p>{{ $t('dashboard.noMove') }}</p>
                <RouterLink to="/plan" class="btn btn-primary">{{ $t('dashboard.startPlanning') }}</RouterLink>
              </div>
            </section>

            <section class="stack">
              <h2 class="panel-title">{{ $t('dashboard.upcoming') }}</h2>
              <div class="card">
                <p v-if="!dashboard.upcomingTasks.length" class="text-muted">{{ $t('dashboard.noUpcoming') }}</p>
                <ul class="upcoming">
                  <li v-for="item in dashboard.upcomingTasks" :key="item.task.id">
                    <RouterLink :to="`/moves/${item.task.moveID}`">{{ item.task.title }}</RouterLink>
                    <span class="text-small" :class="item.task.dueDate && daysUntil(item.task.dueDate) < 0 ? 'overdue' : 'text-muted'">
                      {{ date(item.task.dueDate) }} · {{ item.moveTitle }}
                    </span>
                  </li>
                </ul>
              </div>
            </section>
          </div>

          <section class="stack">
            <div class="row">
              <h2 class="panel-title">{{ $t('dashboard.notes') }}</h2>
              <span class="spacer" />
              <input v-model="noteSearch" class="input note-search" type="search" :placeholder="$t('dashboard.searchNotes')" :aria-label="$t('dashboard.searchNotes')" maxlength="100" />
              <select v-model="noteCategory" class="input note-filter" :aria-label="$t('notes.category')">
                <option value="">{{ $t('move.filterAll') }}</option>
                <option v-for="c in NOTE_CATEGORIES" :key="c" :value="c">{{ $t(`notes.categories.${c}`) }}</option>
              </select>
              <button type="button" class="btn btn-primary btn-sm" @click="noteModal = { open: true, note: null }">+ {{ $t('dashboard.newNote') }}</button>
            </div>
            <p v-if="!notes.length" class="text-muted">{{ $t('dashboard.noNotes') }}</p>
            <div class="grid grid-3">
              <NoteCard
                v-for="note in notes"
                :key="note.id"
                :note="note"
                :move-title="note.moveID ? moveTitles[note.moveID] : undefined"
                @edit="noteModal = { open: true, note: $event }"
                @remove="removeNote"
                @toggle-pin="togglePin"
              />
            </div>
          </section>
        </div>
      </AsyncState>
    </div>

    <BaseModal :open="noteModal.open" :title="noteModal.note ? $t('notes.editTitle') : $t('notes.newTitle')" @close="noteModal = { open: false, note: null }">
      <NoteForm v-if="noteModal.open" :key="noteModal.note?.id ?? 'new'" :initial="noteModal.note" :moves="moves" :submitting="submitting" @submit="saveNote" @cancel="noteModal = { open: false, note: null }" />
    </BaseModal>
  </div>
</template>

<style scoped>
.dashboard-header {
  padding: var(--space-2xl) 0;
  background:
    radial-gradient(ellipse at top left, rgba(10, 132, 255, 0.3), transparent 60%),
    var(--color-background-soft);
  border-bottom: 1px solid var(--color-border);
}

.dashboard-header p {
  margin-top: var(--space-2xs);
}

.section {
  padding-top: var(--space-xl);
}

.stats {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(160px, 1fr));
  gap: var(--space-md);
}

.stat {
  display: flex;
  flex-direction: column;
  gap: var(--space-2xs);
}

.stat-value {
  font-size: var(--font-size-3xl);
  font-weight: var(--font-weight-bold);
  line-height: 1.1;
}

.stat-value small {
  font-size: var(--font-size-lg);
  color: var(--color-text-mute);
}

.stat-label {
  font-size: var(--font-size-sm);
  color: var(--color-text-soft);
}

.stat.warn .stat-value {
  color: var(--color-error);
}

.columns {
  display: grid;
  gap: var(--space-lg);
}

.empty {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-md);
}

.upcoming {
  list-style: none;
  display: flex;
  flex-direction: column;
}

.upcoming li {
  display: flex;
  flex-direction: column;
  padding: var(--space-xs) 0;
  border-bottom: 1px solid var(--color-border);
}

.upcoming li:last-child {
  border-bottom: none;
}

.overdue {
  color: var(--color-error);
}

.note-search {
  max-width: 220px;
  padding: 0.4rem 0.75rem;
  font-size: var(--font-size-sm);
}

.note-filter {
  width: auto;
  padding: 0.4rem 0.75rem;
  font-size: var(--font-size-sm);
}

@media (min-width: 900px) {
  .columns {
    grid-template-columns: 1fr 1fr;
  }
}
</style>

<script setup lang="ts">
import { computed } from 'vue'
import { RouterLink } from 'vue-router'
import type { Move } from '@/services/api'
import { useFormat } from '@/composables/useFormat'
import { daysUntil } from '@/utils/dates'

const props = defineProps<{ move: Move }>()
const { date, percent } = useFormat()

const days = computed(() => daysUntil(props.move.moveDate))
const statusClass = computed(
  () => ({ planning: 'badge-primary', in_progress: 'badge-warning', completed: 'badge-success', cancelled: '' })[props.move.status],
)
</script>

<template>
  <RouterLink :to="`/moves/${move.id}`" class="card move-card">
    <div class="row">
      <h3 class="card-title">{{ move.title }}</h3>
      <span class="spacer" />
      <span class="badge" :class="statusClass">{{ $t(`plan.status.${move.status}`) }}</span>
    </div>
    <p class="text-small">{{ move.fromLocation }} → {{ move.toLocation }}</p>
    <div class="row text-small">
      <span>📅 {{ date(move.moveDate, 'long') }}</span>
      <span v-if="move.status === 'planning' || move.status === 'in_progress'" class="text-muted">
        · {{ days >= 0 ? $t('dashboard.daysLeft', days) : $t('dashboard.daysAgo', -days) }}
      </span>
    </div>
    <div class="progress" role="progressbar" :aria-valuenow="Math.round(move.progress * 100)" aria-valuemin="0" aria-valuemax="100">
      <div class="progress-bar" :style="{ width: `${move.progress * 100}%` }" />
    </div>
    <p class="text-small text-muted">
      {{ $t('plan.tasksDone', { done: move.completedTaskCount, total: move.taskCount }) }} · {{ percent(move.progress) }}
    </p>
  </RouterLink>
</template>

<style scoped>
.move-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}
</style>

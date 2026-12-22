<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { companyApi, MOVE_STATUSES, neighborhoodApi, type Company, type Move, type MoveInput, type Neighborhood } from '@/services/api'
import { fromApiDate, toApiDate, todayInputValue } from '@/utils/dates'

const props = defineProps<{ initial?: Move | null; submitting?: boolean; presetNeighborhoodId?: string }>()
const emit = defineEmits<{ submit: [input: MoveInput]; cancel: [] }>()

const isEdit = Boolean(props.initial)
const form = reactive({
  title: props.initial?.title ?? '',
  moveDate: fromApiDate(props.initial?.moveDate) || '',
  fromLocation: props.initial?.fromLocation ?? '',
  toLocation: props.initial?.toLocation ?? '',
  status: props.initial?.status ?? 'planning',
  budget: props.initial?.budget ?? (null as number | null),
  companyID: props.initial?.companyID ?? '',
  neighborhoodID: props.initial?.neighborhoodID ?? props.presetNeighborhoodId ?? '',
  generateChecklist: true,
})

const companies = ref<Company[]>([])
const neighborhoods = ref<Neighborhood[]>([])

onMounted(async () => {
  // Options are a convenience; the form still works if they fail to load.
  const [c, n] = await Promise.allSettled([companyApi.list({ sort: 'name' }), neighborhoodApi.list({ sort: 'name', per: 50 })])
  if (c.status === 'fulfilled') companies.value = c.value
  if (n.status === 'fulfilled') neighborhoods.value = n.value.items
})

function submit() {
  emit('submit', {
    title: form.title.trim(),
    moveDate: toApiDate(form.moveDate),
    fromLocation: form.fromLocation.trim(),
    toLocation: form.toLocation.trim(),
    status: form.status,
    // `v-model.number` yields '' for an emptied field.
    budget: typeof form.budget === 'number' && Number.isFinite(form.budget) ? form.budget : null,
    companyID: form.companyID || null,
    neighborhoodID: form.neighborhoodID || null,
    generateChecklist: isEdit ? undefined : form.generateChecklist,
  })
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <label for="move-title">{{ $t('plan.form.title') }}</label>
      <input id="move-title" v-model="form.title" class="input" required maxlength="120" :placeholder="$t('plan.form.titlePlaceholder')" />
    </div>

    <div class="form-row">
      <div class="field">
        <label for="move-date">{{ $t('plan.form.moveDate') }}</label>
        <input id="move-date" v-model="form.moveDate" class="input" type="date" required :min="isEdit ? undefined : todayInputValue()" max="2100-12-31" />
      </div>
      <div class="field">
        <label for="move-budget">{{ $t('plan.form.budget') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
        <input id="move-budget" v-model.number="form.budget" class="input" type="number" min="0" step="10" inputmode="numeric" />
      </div>
    </div>

    <div class="form-row">
      <div class="field">
        <label for="move-from">{{ $t('plan.form.from') }}</label>
        <input id="move-from" v-model="form.fromLocation" class="input" required maxlength="200" :placeholder="$t('plan.form.fromPlaceholder')" />
      </div>
      <div class="field">
        <label for="move-to">{{ $t('plan.form.to') }}</label>
        <input id="move-to" v-model="form.toLocation" class="input" required maxlength="200" :placeholder="$t('plan.form.toPlaceholder')" />
      </div>
    </div>

    <div class="form-row">
      <div class="field">
        <label for="move-neighborhood">{{ $t('plan.form.neighborhood') }}</label>
        <select id="move-neighborhood" v-model="form.neighborhoodID" class="input">
          <option value="">{{ $t('plan.form.none') }}</option>
          <option v-for="n in neighborhoods" :key="n.id" :value="n.id">{{ n.name }} · {{ n.city }}</option>
        </select>
      </div>
      <div class="field">
        <label for="move-company">{{ $t('plan.form.company') }}</label>
        <select id="move-company" v-model="form.companyID" class="input">
          <option value="">{{ $t('plan.form.none') }}</option>
          <option v-for="c in companies" :key="c.id" :value="c.id">{{ c.name }}</option>
        </select>
      </div>
    </div>

    <div v-if="isEdit" class="field">
      <label for="move-status">{{ $t('plan.form.status') }}</label>
      <select id="move-status" v-model="form.status" class="input">
        <option v-for="status in MOVE_STATUSES" :key="status" :value="status">{{ $t(`plan.status.${status}`) }}</option>
      </select>
    </div>

    <label v-else class="checkbox">
      <input v-model="form.generateChecklist" type="checkbox" />
      {{ $t('plan.form.generateChecklist') }}
    </label>

    <div class="row">
      <span class="spacer" />
      <button type="button" class="btn btn-ghost" @click="emit('cancel')">{{ $t('common.cancel') }}</button>
      <button type="submit" class="btn btn-primary" :disabled="submitting">
        {{ submitting ? $t('common.saving') : isEdit ? $t('common.save') : $t('plan.form.create') }}
      </button>
    </div>
  </form>
</template>

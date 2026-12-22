<script setup lang="ts">
import { reactive } from 'vue'
import { companyApi, MOVE_STATUSES, neighborhoodApi, type Move, type MoveInput } from '@/services/api'
import SearchSelect, { type SearchOption } from './SearchSelect.vue'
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

// Both catalogues are large (thousands of districts, hundreds of companies): search server-side.
const searchNeighborhoods = async (q: string): Promise<SearchOption[]> =>
  (await neighborhoodApi.list({ q: q || undefined, sort: 'name', per: 8 })).items.map((n) => ({ id: n.id, label: n.name, detail: n.municipality }))
const resolveNeighborhood = async (id: string): Promise<SearchOption> => {
  const n = await neighborhoodApi.get(id)
  return { id: n.id, label: n.name, detail: n.municipality }
}
const searchCompanies = async (q: string): Promise<SearchOption[]> =>
  (await companyApi.list({ q: q || undefined, sort: 'name', per: 8 })).items.map((c) => ({ id: c.id, label: c.name, detail: c.city }))
const resolveCompany = async (id: string): Promise<SearchOption> => {
  const c = await companyApi.get(id)
  return { id: c.id, label: c.name, detail: c.city }
}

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
        <label for="move-neighborhood">{{ $t('plan.form.neighborhood') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
        <SearchSelect
          id="move-neighborhood"
          v-model="form.neighborhoodID"
          :placeholder="$t('plan.form.searchNeighborhood')"
          :search="searchNeighborhoods"
          :resolve="resolveNeighborhood"
        />
      </div>
      <div class="field">
        <label for="move-company">{{ $t('plan.form.company') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
        <SearchSelect id="move-company" v-model="form.companyID" :placeholder="$t('plan.form.searchCompany')" :search="searchCompanies" :resolve="resolveCompany" />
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

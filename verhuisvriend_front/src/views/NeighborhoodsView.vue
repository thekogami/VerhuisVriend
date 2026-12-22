<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { neighborhoodApi, type Neighborhood, type NeighborhoodQuery, type NeighborhoodSort } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import AsyncState from '@/components/AsyncState.vue'
import NeighborhoodCard from '@/components/NeighborhoodCard.vue'
import PaginationBar from '@/components/PaginationBar.vue'

const route = useRoute()
const router = useRouter()

const neighborhoods = ref<Neighborhood[]>([])
const municipalities = ref<string[]>([])
const total = ref(0)
const pageCount = ref(0)
const loading = ref(true)
const error = ref<string | null>(null)

const numberOrNull = (value: unknown) => (value != null && value !== '' && Number.isFinite(Number(value)) ? Number(value) : null)

// Filters live in the URL so results are shareable and survive reloads / back navigation.
const filters = reactive({
  q: String(route.query.q ?? ''),
  municipality: String(route.query.municipality ?? ''),
  maxHomeValue: numberOrNull(route.query.maxHomeValue),
  maxStationKm: numberOrNull(route.query.maxStationKm),
  sort: (route.query.sort as NeighborhoodSort) ?? 'name',
  page: Number(route.query.page ?? 1) || 1,
})

const hasFilters = computed(() => Boolean(filters.q || filters.municipality || filters.maxHomeValue || filters.maxStationKm))
const positive = (value: number | null) => (typeof value === 'number' && value > 0 ? value : undefined)

function toQuery(): NeighborhoodQuery {
  return {
    q: filters.q.trim() || undefined,
    municipality: filters.municipality || undefined,
    maxHomeValue: positive(filters.maxHomeValue),
    maxStationKm: positive(filters.maxStationKm),
    sort: filters.sort,
    page: filters.page,
    per: 12,
  }
}

let requestId = 0
async function load() {
  const current = ++requestId
  loading.value = true
  error.value = null
  try {
    const page = await neighborhoodApi.list(toQuery())
    if (current !== requestId) return // a newer request superseded this one
    neighborhoods.value = page.items
    total.value = page.metadata.total
    pageCount.value = page.metadata.pageCount
  } catch (err) {
    if (current === requestId) error.value = getErrorMessage(err)
  } finally {
    if (current === requestId) loading.value = false
  }
}

let debounce: number | undefined
watch(
  () => ({ ...filters }),
  (next, prev) => {
    // Any filter change except paging resets to page 1.
    if (prev && next.page === prev.page && filters.page !== 1) {
      filters.page = 1
      return
    }
    const { page, per, ...rest } = toQuery()
    void per
    router.replace({
      query: {
        ...Object.fromEntries(Object.entries(rest).filter(([, v]) => v !== undefined).map(([k, v]) => [k, String(v)])),
        page: page && page > 1 ? String(page) : undefined,
      },
    })
    window.clearTimeout(debounce)
    const typing = next.q !== prev?.q || next.maxHomeValue !== prev?.maxHomeValue || next.maxStationKm !== prev?.maxStationKm
    debounce = window.setTimeout(load, typing ? 300 : 0)
  },
)

function clearFilters() {
  Object.assign(filters, { q: '', municipality: '', maxHomeValue: null, maxStationKm: null, sort: 'name', page: 1 })
}

onMounted(async () => {
  void load()
  try {
    municipalities.value = await neighborhoodApi.municipalities()
  } catch {
    /* the municipality filter simply stays empty */
  }
})
</script>

<template>
  <div>
    <section class="page-header">
      <div class="container">
        <h1>{{ $t('neighborhoods.title') }}</h1>
        <p>{{ $t('neighborhoods.subtitle') }}</p>
      </div>
    </section>

    <section class="filters-bar">
      <form class="container filters" role="search" @submit.prevent>
        <div class="field grow">
          <label for="q">{{ $t('neighborhoods.filters.search') }}</label>
          <input id="q" v-model="filters.q" class="input" type="search" :placeholder="$t('neighborhoods.filters.searchPlaceholder')" maxlength="100" />
        </div>
        <div class="field">
          <label for="municipality">{{ $t('neighborhoods.filters.municipality') }}</label>
          <select id="municipality" v-model="filters.municipality" class="input">
            <option value="">{{ $t('neighborhoods.filters.allMunicipalities') }}</option>
            <option v-for="m in municipalities" :key="m" :value="m">{{ m }}</option>
          </select>
        </div>
        <div class="field">
          <label for="maxHomeValue">{{ $t('neighborhoods.filters.maxHomeValue') }}</label>
          <input id="maxHomeValue" v-model.number="filters.maxHomeValue" class="input" type="number" min="0" step="25000" placeholder="400000" />
        </div>
        <div class="field">
          <label for="maxStationKm">{{ $t('neighborhoods.filters.maxStationKm') }}</label>
          <input id="maxStationKm" v-model.number="filters.maxStationKm" class="input" type="number" min="0" step="0.5" placeholder="2" />
        </div>
        <div class="field">
          <label for="sort">{{ $t('neighborhoods.filters.sort') }}</label>
          <select id="sort" v-model="filters.sort" class="input">
            <option value="name">{{ $t('neighborhoods.filters.sortName') }}</option>
            <option value="population">{{ $t('neighborhoods.filters.sortPopulation') }}</option>
            <option value="homeValue">{{ $t('neighborhoods.filters.sortHomeValue') }}</option>
            <option value="station">{{ $t('neighborhoods.filters.sortStation') }}</option>
          </select>
        </div>
        <button v-if="hasFilters" type="button" class="btn btn-ghost" @click="clearFilters">{{ $t('neighborhoods.filters.clear') }}</button>
      </form>
    </section>

    <section class="section">
      <div class="container">
        <p v-if="!loading && !error" class="text-small text-muted results" aria-live="polite">{{ $t('common.results', total) }}</p>
        <AsyncState :loading="loading" :error="error" :empty="!neighborhoods.length" :empty-text="$t('neighborhoods.empty')" @retry="load">
          <template #empty>
            <button type="button" class="btn btn-secondary" @click="clearFilters">{{ $t('neighborhoods.filters.clear') }}</button>
          </template>
          <div class="grid grid-3">
            <NeighborhoodCard v-for="n in neighborhoods" :key="n.id" :neighborhood="n" />
          </div>
          <PaginationBar :page="filters.page" :page-count="pageCount" @change="filters.page = $event" />
        </AsyncState>
        <p class="text-small text-muted attribution">{{ $t('neighborhoods.attribution') }}</p>
      </div>
    </section>
  </div>
</template>

<style scoped>
.filters-bar {
  position: sticky;
  top: 64px;
  z-index: 10;
  background: rgba(0, 0, 0, 0.85);
  backdrop-filter: blur(12px);
  border-bottom: 1px solid var(--color-border);
  padding: var(--space-md) 0;
}

.filters {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-end;
  gap: var(--space-md);
}

.filters .field {
  min-width: 140px;
}

.filters .grow {
  flex: 1 1 220px;
}

.results {
  margin-bottom: var(--space-md);
}

.attribution {
  margin-top: var(--space-xl);
  text-align: center;
}

.section {
  padding-top: var(--space-xl);
}
</style>

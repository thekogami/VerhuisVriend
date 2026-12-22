<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { neighborhoodApi, type Neighborhood, type NeighborhoodQuery } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import AsyncState from '@/components/AsyncState.vue'
import NeighborhoodCard from '@/components/NeighborhoodCard.vue'
import PaginationBar from '@/components/PaginationBar.vue'

const route = useRoute()
const router = useRouter()

const neighborhoods = ref<Neighborhood[]>([])
const cities = ref<string[]>([])
const total = ref(0)
const pageCount = ref(0)
const loading = ref(true)
const error = ref<string | null>(null)

// Filters live in the URL so results are shareable and survive reloads / back navigation.
const filters = reactive({
  q: String(route.query.q ?? ''),
  city: String(route.query.city ?? ''),
  maxRent: route.query.maxRent ? Number(route.query.maxRent) : (null as number | null),
  minRating: route.query.minRating ? Number(route.query.minRating) : (null as number | null),
  sort: (route.query.sort as NeighborhoodQuery['sort']) ?? 'rating',
  page: Number(route.query.page ?? 1) || 1,
})

const hasFilters = computed(() => Boolean(filters.q || filters.city || filters.maxRent || filters.minRating))

function toQuery(): NeighborhoodQuery {
  return {
    q: filters.q.trim() || undefined,
    city: filters.city || undefined,
    maxRent: typeof filters.maxRent === 'number' && filters.maxRent > 0 ? filters.maxRent : undefined,
    minRating: filters.minRating ?? undefined,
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
    router.replace({ query: { ...rest, page: page && page > 1 ? String(page) : undefined } })
    window.clearTimeout(debounce)
    debounce = window.setTimeout(load, next.q !== prev?.q ? 300 : 0)
  },
)

function clearFilters() {
  Object.assign(filters, { q: '', city: '', maxRent: null, minRating: null, sort: 'rating', page: 1 })
}

onMounted(async () => {
  void load()
  try {
    cities.value = await neighborhoodApi.cities()
  } catch {
    /* the city filter simply stays empty */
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
          <label for="city">{{ $t('neighborhoods.filters.city') }}</label>
          <select id="city" v-model="filters.city" class="input">
            <option value="">{{ $t('neighborhoods.filters.allCities') }}</option>
            <option v-for="city in cities" :key="city" :value="city">{{ city }}</option>
          </select>
        </div>
        <div class="field">
          <label for="maxRent">{{ $t('neighborhoods.filters.maxRent') }}</label>
          <input id="maxRent" v-model.number="filters.maxRent" class="input" type="number" min="0" step="50" placeholder="800" />
        </div>
        <div class="field">
          <label for="minRating">{{ $t('neighborhoods.filters.minRating') }}</label>
          <select id="minRating" v-model="filters.minRating" class="input">
            <option :value="null">{{ $t('neighborhoods.filters.any') }}</option>
            <option v-for="r in [3, 3.5, 4, 4.5]" :key="r" :value="r">{{ r }}+ ★</option>
          </select>
        </div>
        <div class="field">
          <label for="sort">{{ $t('neighborhoods.filters.sort') }}</label>
          <select id="sort" v-model="filters.sort" class="input">
            <option value="rating">{{ $t('neighborhoods.filters.sortRating') }}</option>
            <option value="rent">{{ $t('neighborhoods.filters.sortRent') }}</option>
            <option value="name">{{ $t('neighborhoods.filters.sortName') }}</option>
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

.section {
  padding-top: var(--space-xl);
}
</style>

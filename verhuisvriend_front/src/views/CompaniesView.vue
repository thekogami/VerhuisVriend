<script setup lang="ts">
import { computed, onMounted, reactive, ref, watch } from 'vue'
import { RouterLink } from 'vue-router'
import { companyApi, type Company, type CompanyQuery } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useFormat } from '@/composables/useFormat'
import AsyncState from '@/components/AsyncState.vue'
import StarRating from '@/components/StarRating.vue'

const { currency, decimal } = useFormat()

const all = ref<Company[]>([])
const companies = ref<Company[]>([])
const loading = ref(true)
const error = ref<string | null>(null)
const filters = reactive<Required<Pick<CompanyQuery, 'sort'>> & { q: string; city: string; language: string }>({
  q: '',
  city: '',
  language: '',
  sort: 'rating',
})

// Options come from the full (unfiltered) catalogue.
const cityOptions = computed(() => [...new Set(all.value.flatMap((c) => c.serviceAreas))].sort())
const languageOptions = computed(() => [...new Set(all.value.flatMap((c) => c.languagesSpoken))].sort())

let requestId = 0
async function load() {
  const current = ++requestId
  loading.value = true
  error.value = null
  try {
    const result = await companyApi.list({
      q: filters.q.trim() || undefined,
      city: filters.city || undefined,
      language: filters.language || undefined,
      sort: filters.sort,
    })
    if (current !== requestId) return
    companies.value = result
    if (!filters.q && !filters.city && !filters.language) all.value = result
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
    window.clearTimeout(debounce)
    debounce = window.setTimeout(load, next.q !== prev.q ? 300 : 0)
  },
)

onMounted(load)
</script>

<template>
  <div>
    <section class="page-header">
      <div class="container">
        <h1>{{ $t('companies.title') }}</h1>
        <p>{{ $t('companies.subtitle') }}</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack">
        <form class="filters" role="search" @submit.prevent>
          <div class="field grow">
            <label for="cq">{{ $t('companies.filters.search') }}</label>
            <input id="cq" v-model="filters.q" class="input" type="search" maxlength="100" :placeholder="$t('companies.filters.searchPlaceholder')" />
          </div>
          <div class="field">
            <label for="ccity">{{ $t('companies.filters.city') }}</label>
            <select id="ccity" v-model="filters.city" class="input">
              <option value="">{{ $t('companies.filters.any') }}</option>
              <option v-for="c in cityOptions" :key="c" :value="c">{{ c }}</option>
            </select>
          </div>
          <div class="field">
            <label for="clang">{{ $t('companies.filters.language') }}</label>
            <select id="clang" v-model="filters.language" class="input">
              <option value="">{{ $t('companies.filters.any') }}</option>
              <option v-for="l in languageOptions" :key="l" :value="l">{{ l }}</option>
            </select>
          </div>
          <div class="field">
            <label for="csort">{{ $t('companies.filters.sort') }}</label>
            <select id="csort" v-model="filters.sort" class="input">
              <option value="rating">{{ $t('companies.filters.sortRating') }}</option>
              <option value="price">{{ $t('companies.filters.sortPrice') }}</option>
              <option value="name">{{ $t('companies.filters.sortName') }}</option>
            </select>
          </div>
        </form>

        <p class="alert alert-info text-small">{{ $t('companies.demoNotice') }}</p>

        <AsyncState :loading="loading" :error="error" :empty="!companies.length" :empty-text="$t('companies.empty')" @retry="load">
          <div class="grid grid-2">
            <RouterLink v-for="company in companies" :key="company.id" :to="`/companies/${company.id}`" class="card company">
              <div class="head">
                <div>
                  <h2 class="card-title">{{ company.name }}</h2>
                  <p v-if="company.startingPrice != null" class="card-subtitle">{{ $t('companies.from', { price: currency(company.startingPrice) }) }}</p>
                </div>
                <div class="rating">
                  <StarRating :value="company.averageRating ?? 0" />
                  <span class="text-small text-muted">
                    <template v-if="company.averageRating != null">{{ decimal(company.averageRating) }} · </template>
                    {{ $t('companies.reviews', company.reviewCount) }}
                  </span>
                </div>
              </div>
              <p v-if="company.description" class="text-small">{{ company.description }}</p>
              <div class="stat-list">
                <span>📍 {{ company.serviceAreas.join(', ') }}</span>
              </div>
              <div class="tag-list">
                <span v-for="s in company.servicesOffered" :key="s" class="badge badge-primary">{{ s }}</span>
                <span v-for="l in company.languagesSpoken" :key="l" class="badge">{{ l }}</span>
              </div>
            </RouterLink>
          </div>
        </AsyncState>
      </div>
    </section>
  </div>
</template>

<style scoped>
.filters {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-end;
  gap: var(--space-md);
}

.filters .field {
  min-width: 150px;
}

.filters .grow {
  flex: 1 1 220px;
}

.company {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.head {
  display: flex;
  justify-content: space-between;
  gap: var(--space-md);
  align-items: flex-start;
}

.rating {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: var(--space-2xs);
  text-align: right;
}

.section {
  padding-top: var(--space-xl);
}
</style>

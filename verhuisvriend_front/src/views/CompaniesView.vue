<script setup lang="ts">
import { onMounted, reactive, ref, watch } from 'vue'
import { RouterLink, useRoute } from 'vue-router'
import { companyApi, type Company, type CompanyQuery } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useFormat } from '@/composables/useFormat'
import { useAuthStore } from '@/stores/auth'
import AsyncState from '@/components/AsyncState.vue'
import CompanyBadges from '@/components/CompanyBadges.vue'
import PaginationBar from '@/components/PaginationBar.vue'
import StarRating from '@/components/StarRating.vue'

const route = useRoute()
const auth = useAuthStore()
const { currency, decimal } = useFormat()

/** Languages offered in the filter; listings store language names in English. */
const LANGUAGES = ['Dutch', 'English', 'German', 'French', 'Spanish', 'Portuguese', 'Polish', 'Turkish', 'Arabic']

const companies = ref<Company[]>([])
const total = ref(0)
const pageCount = ref(0)
const loading = ref(true)
const error = ref<string | null>(null)
const filters = reactive<{ q: string; city: string; language: string; verified: boolean; sort: NonNullable<CompanyQuery['sort']>; page: number }>({
  q: '',
  city: typeof route.query.city === 'string' ? route.query.city : '',
  language: '',
  verified: false,
  sort: 'rating',
  page: 1,
})

let requestId = 0
async function load() {
  const current = ++requestId
  loading.value = true
  error.value = null
  try {
    const result = await companyApi.list({
      q: filters.q.trim() || undefined,
      city: filters.city.trim() || undefined,
      language: filters.language || undefined,
      verified: filters.verified || undefined,
      sort: filters.sort,
      page: filters.page,
      per: 12,
    })
    if (current !== requestId) return
    companies.value = result.items
    total.value = result.metadata.total
    pageCount.value = result.metadata.pageCount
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
    if (next.page === prev.page && filters.page !== 1) {
      filters.page = 1
      return
    }
    window.clearTimeout(debounce)
    debounce = window.setTimeout(load, next.q !== prev.q || next.city !== prev.city ? 300 : 0)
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
        <div class="row header-actions">
          <RouterLink :to="auth.isAuthenticated ? '/companies/new' : { name: 'auth', query: { redirect: '/companies/new' } }" class="btn btn-secondary btn-sm">
            ＋ {{ $t('companies.suggest') }}
          </RouterLink>
          <RouterLink to="/legal/reviews" class="btn btn-ghost btn-sm">{{ $t('companyDetail.reviewPolicy') }}</RouterLink>
        </div>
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
            <input id="ccity" v-model="filters.city" class="input" type="search" maxlength="100" placeholder="Utrecht" />
          </div>
          <div class="field">
            <label for="clang">{{ $t('companies.filters.language') }}</label>
            <select id="clang" v-model="filters.language" class="input">
              <option value="">{{ $t('companies.filters.any') }}</option>
              <option v-for="l in LANGUAGES" :key="l" :value="l">{{ l }}</option>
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
          <label class="checkbox verified-filter">
            <input v-model="filters.verified" type="checkbox" />
            {{ $t('companies.filters.verifiedOnly') }}
          </label>
        </form>

        <p v-if="!loading && !error" class="text-small text-muted" aria-live="polite">{{ $t('common.results', total) }}</p>
        <AsyncState :loading="loading" :error="error" :empty="!companies.length" :empty-text="$t('companies.empty')" @retry="load">
          <div class="grid grid-2">
            <RouterLink v-for="company in companies" :key="company.id" :to="`/companies/${company.id}`" class="card company">
              <div class="head">
                <div>
                  <h2 class="card-title">{{ company.name }}</h2>
                  <p class="card-subtitle">
                    <template v-if="company.city">📍 {{ company.city }}</template>
                    <template v-if="company.startingPrice != null"> · {{ $t('companies.from', { price: currency(company.startingPrice) }) }}</template>
                  </p>
                </div>
                <div class="rating">
                  <StarRating :value="company.averageRating ?? 0" />
                  <span class="text-small text-muted">
                    <template v-if="company.averageRating != null">{{ decimal(company.averageRating) }} · </template>
                    {{ $t('companies.reviews', company.reviewCount) }}
                  </span>
                </div>
              </div>
              <CompanyBadges :company="company" />
              <p v-if="company.description" class="text-small description">{{ company.description }}</p>
              <div v-if="company.servicesOffered.length || company.languagesSpoken.length" class="tag-list">
                <span v-for="s in company.servicesOffered" :key="s" class="badge badge-primary">{{ s }}</span>
                <span v-for="l in company.languagesSpoken" :key="l" class="badge">{{ l }}</span>
              </div>
            </RouterLink>
          </div>
          <PaginationBar :page="filters.page" :page-count="pageCount" @change="filters.page = $event" />
        </AsyncState>
        <p class="text-small text-muted text-center">{{ $t('companies.osmAttribution') }}</p>
      </div>
    </section>
  </div>
</template>

<style scoped>
.header-actions {
  margin-top: var(--space-md);
}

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

.verified-filter {
  padding-bottom: var(--space-xs);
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

.description {
  display: -webkit-box;
  -webkit-line-clamp: 3;
  line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.section {
  padding-top: var(--space-xl);
}
</style>

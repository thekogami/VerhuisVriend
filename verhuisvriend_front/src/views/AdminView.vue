<script setup lang="ts">
import { ref, watch } from 'vue'
import { RouterLink } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { adminApi, type Company, type CompanyClaim, type ReviewReport } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import AsyncState from '@/components/AsyncState.vue'
import PaginationBar from '@/components/PaginationBar.vue'

type Tab = 'companies' | 'claims' | 'reports'

const { t } = useI18n()
const toast = useToastStore()
const { date } = useFormat()

const tab = ref<Tab>('claims')
const page = ref(1)
const pageCount = ref(0)
const loading = ref(false)
const error = ref<string | null>(null)
const busyID = ref<string | null>(null)

const companies = ref<Company[]>([])
const claims = ref<CompanyClaim[]>([])
const reports = ref<ReviewReport[]>([])

async function load() {
  loading.value = true
  error.value = null
  try {
    if (tab.value === 'companies') {
      const result = await adminApi.companies('pending', page.value)
      companies.value = result.items
      pageCount.value = result.metadata.pageCount
    } else if (tab.value === 'claims') {
      const result = await adminApi.claims('pending', page.value)
      claims.value = result.items
      pageCount.value = result.metadata.pageCount
    } else {
      const result = await adminApi.reports('open', page.value)
      reports.value = result.items
      pageCount.value = result.metadata.pageCount
    }
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

async function act(id: string, action: () => Promise<unknown>) {
  busyID.value = id
  try {
    await action()
    toast.success(t('admin.done'))
    await load()
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    busyID.value = null
  }
}

function selectTab(next: Tab) {
  tab.value = next
  page.value = 1
}

watch([tab, page], load, { immediate: true })
</script>

<template>
  <div class="container section stack">
    <header>
      <h1>{{ $t('admin.title') }}</h1>
      <p class="text-muted">{{ $t('admin.subtitle') }}</p>
    </header>

    <div class="tabs" role="tablist">
      <button v-for="key in ['claims', 'companies', 'reports'] as const" :key="key" type="button" role="tab" :aria-selected="tab === key" @click="selectTab(key)">
        {{ $t(`admin.tabs.${key}`) }}
      </button>
    </div>

    <AsyncState
      :loading="loading"
      :error="error"
      :empty="(tab === 'companies' && !companies.length) || (tab === 'claims' && !claims.length) || (tab === 'reports' && !reports.length)"
      :empty-text="$t('admin.empty')"
      @retry="load"
    >
      <div v-if="tab === 'claims'" class="stack">
        <article v-for="claim in claims" :key="claim.id" class="card stack">
          <div class="row">
            <RouterLink :to="`/companies/${claim.companyID}`"><strong>{{ claim.companyName }}</strong></RouterLink>
            <span class="spacer" />
            <span class="text-small text-muted">{{ date(claim.createdAt) }}</span>
          </div>
          <dl class="details">
            <dt>{{ $t('admin.claimant') }}</dt>
            <dd>{{ claim.claimantName }} · {{ claim.claimantEmail }}</dd>
            <dt>{{ $t('companyDetail.jobTitle') }}</dt>
            <dd>{{ claim.jobTitle }}</dd>
            <dt>KvK</dt>
            <dd>
              {{ claim.kvkNumber }} ·
              <a :href="`https://www.kvk.nl/zoeken/?source=all&q=${encodeURIComponent(claim.kvkNumber)}`" target="_blank" rel="noopener noreferrer">{{ $t('admin.checkKvk') }} ↗</a>
            </dd>
            <template v-if="claim.message">
              <dt>{{ $t('companyDetail.claimMessage') }}</dt>
              <dd class="pre">{{ claim.message }}</dd>
            </template>
          </dl>
          <div class="row">
            <span class="spacer" />
            <button type="button" class="btn btn-ghost btn-sm" :disabled="busyID === claim.id" @click="act(claim.id, () => adminApi.decideClaim(claim.id, 'rejected'))">
              {{ $t('admin.reject') }}
            </button>
            <button type="button" class="btn btn-primary btn-sm" :disabled="busyID === claim.id" @click="act(claim.id, () => adminApi.decideClaim(claim.id, 'approved'))">
              {{ $t('admin.approve') }}
            </button>
          </div>
        </article>
      </div>

      <div v-else-if="tab === 'companies'" class="stack">
        <article v-for="company in companies" :key="company.id" class="card stack">
          <div class="row">
            <RouterLink :to="`/companies/${company.id}`"><strong>{{ company.name }}</strong></RouterLink>
            <span class="badge">{{ $t(`admin.sources.${company.source}`) }}</span>
            <span class="spacer" />
            <span class="text-small text-muted">{{ [company.city, company.kvkNumber ? `KvK ${company.kvkNumber}` : null].filter(Boolean).join(' · ') }}</span>
          </div>
          <p v-if="company.description" class="text-small">{{ company.description }}</p>
          <div class="row">
            <span class="spacer" />
            <button type="button" class="btn btn-ghost btn-sm" :disabled="busyID === company.id" @click="act(company.id, () => adminApi.setCompanyStatus(company.id, 'rejected'))">
              {{ $t('admin.reject') }}
            </button>
            <button type="button" class="btn btn-primary btn-sm" :disabled="busyID === company.id" @click="act(company.id, () => adminApi.setCompanyStatus(company.id, 'approved'))">
              {{ $t('admin.approve') }}
            </button>
          </div>
        </article>
      </div>

      <div v-else class="stack">
        <article v-for="report in reports" :key="report.id" class="card stack">
          <div class="row">
            <span class="badge badge-warning">{{ $t(`companyDetail.reasons.${report.reason}`) }}</span>
            <RouterLink v-if="report.companyID" :to="`/companies/${report.companyID}`" class="text-small">{{ $t('admin.viewCompany') }}</RouterLink>
            <span class="spacer" />
            <span class="text-small text-muted">{{ date(report.createdAt) }}</span>
          </div>
          <blockquote class="quote">
            <strong>{{ '★'.repeat(report.reviewRating ?? 0) }}</strong>
            <p class="pre">{{ report.reviewComment || '—' }}</p>
          </blockquote>
          <p v-if="report.details" class="text-small pre">{{ report.details }}</p>
          <div class="row">
            <span class="spacer" />
            <button type="button" class="btn btn-ghost btn-sm" :disabled="busyID === report.id" @click="act(report.id, () => adminApi.decideReport(report.id, 'dismiss'))">
              {{ $t('admin.dismiss') }}
            </button>
            <button type="button" class="btn btn-danger btn-sm" :disabled="busyID === report.id" @click="act(report.id, () => adminApi.decideReport(report.id, 'hide_review'))">
              {{ $t('admin.hideReview') }}
            </button>
          </div>
        </article>
      </div>

      <PaginationBar :page="page" :page-count="pageCount" @change="page = $event" />
    </AsyncState>
  </div>
</template>

<style scoped>
.details {
  display: grid;
  grid-template-columns: max-content 1fr;
  gap: var(--space-2xs) var(--space-md);
  font-size: var(--font-size-sm);
}

.details dt {
  color: var(--color-text-mute);
}

.pre {
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.quote {
  border-left: 3px solid var(--color-border);
  padding-left: var(--space-md);
  margin: 0;
}
</style>

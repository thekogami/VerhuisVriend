<script setup lang="ts">
import { computed, reactive, ref, watch } from 'vue'
import { RouterLink } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { companyApi, REPORT_REASONS, type Company, type ReportReason, type Review } from '@/services/api'
import { getErrorMessage, getErrorStatus } from '@/services/http'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import AsyncState from '@/components/AsyncState.vue'
import BaseModal from '@/components/BaseModal.vue'
import CompanyBadges from '@/components/CompanyBadges.vue'
import StarRating from '@/components/StarRating.vue'
import PaginationBar from '@/components/PaginationBar.vue'

const props = defineProps<{ id: string }>()
const { t } = useI18n()
const auth = useAuthStore()
const toast = useToastStore()
const { currency, date, decimal } = useFormat()

const company = ref<Company | null>(null)
const reviews = ref<Review[]>([])
const reviewPage = ref(1)
const reviewPageCount = ref(0)
const loading = ref(true)
const error = ref<string | null>(null)
const saving = ref(false)
const form = reactive({ rating: 0, comment: '' })

const claimOpen = ref(false)
const claim = reactive({ kvkNumber: '', jobTitle: '', message: '' })
const reportTarget = ref<Review | null>(null)
const report = reactive<{ reason: ReportReason; details: string }>({ reason: 'fake', details: '' })

const myReview = computed(() => reviews.value.find((r) => r.isMine) ?? null)
const canEdit = computed(() => Boolean(company.value && (company.value.isMine || auth.isAdmin)))
const canClaim = computed(() => Boolean(company.value && !company.value.isVerified && company.value.status === 'approved'))
/** Only render http(s) links; the API validates this too (defence in depth). */
const safeWebsite = computed(() => (company.value?.website && /^https?:\/\//i.test(company.value.website) ? company.value.website : null))
const fullAddress = computed(() => {
  const c = company.value
  if (!c) return ''
  return [c.address, [c.postcode, c.city].filter(Boolean).join(' ')].filter(Boolean).join(', ')
})

async function loadReviews(page = 1) {
  const result = await companyApi.reviews(props.id, page)
  reviews.value = result.items
  reviewPage.value = result.metadata.page
  reviewPageCount.value = result.metadata.pageCount
  if (myReview.value) {
    form.rating = myReview.value.rating
    form.comment = myReview.value.comment ?? ''
  }
}

async function load() {
  loading.value = true
  error.value = null
  try {
    company.value = await companyApi.get(props.id)
    document.title = `${company.value.name} · VerhuisVriend`
    await loadReviews()
  } catch (err) {
    company.value = null
    error.value = getErrorStatus(err) === 404 ? t('companyDetail.notFound') : getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

async function saveReview() {
  if (form.rating < 1) return
  saving.value = true
  try {
    await companyApi.saveMyReview(props.id, { rating: form.rating, comment: form.comment.trim() || undefined })
    toast.success(t('companyDetail.reviewSaved'))
    company.value = await companyApi.get(props.id)
    await loadReviews()
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    saving.value = false
  }
}

async function deleteReview() {
  if (!confirm(t('common.confirmDelete'))) return
  saving.value = true
  try {
    await companyApi.deleteMyReview(props.id)
    toast.success(t('companyDetail.reviewDeleted'))
    form.rating = 0
    form.comment = ''
    company.value = await companyApi.get(props.id)
    await loadReviews()
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    saving.value = false
  }
}

async function submitClaim() {
  saving.value = true
  try {
    await companyApi.claim(props.id, {
      kvkNumber: claim.kvkNumber.trim(),
      jobTitle: claim.jobTitle.trim(),
      message: claim.message.trim() || undefined,
    })
    claimOpen.value = false
    Object.assign(claim, { kvkNumber: '', jobTitle: '', message: '' })
    toast.success(t('companyDetail.claimSent'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    saving.value = false
  }
}

function openReport(review: Review) {
  Object.assign(report, { reason: 'fake', details: '' })
  reportTarget.value = review
}

async function submitReport() {
  if (!reportTarget.value) return
  saving.value = true
  try {
    await companyApi.reportReview(props.id, reportTarget.value.id, { reason: report.reason, details: report.details.trim() || undefined })
    reportTarget.value = null
    toast.success(t('companyDetail.reportSent'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    saving.value = false
  }
}

watch(() => props.id, load, { immediate: true })
</script>

<template>
  <div class="container section">
    <RouterLink to="/companies" class="btn btn-ghost btn-sm">← {{ $t('companyDetail.backToList') }}</RouterLink>

    <AsyncState :loading="loading" :error="error" @retry="load">
      <div v-if="company" class="layout">
        <div class="stack">
          <header class="stack-sm">
            <h1>{{ company.name }}</h1>
            <CompanyBadges :company="company" />
            <div class="row rating">
              <StarRating :value="company.averageRating ?? 0" />
              <strong v-if="company.averageRating != null">{{ decimal(company.averageRating) }}</strong>
              <span class="text-muted">{{ $t('companies.reviews', company.reviewCount) }}</span>
            </div>
            <p v-if="company.description" class="lead">{{ company.description }}</p>
          </header>

          <p v-if="company.status === 'pending'" class="alert alert-warning">{{ $t('companyDetail.pendingNotice') }}</p>
          <p v-else-if="!company.isVerified" class="alert alert-info text-small">
            {{ company.source === 'osm' ? $t('companyDetail.unverifiedOsmNotice') : $t('companyDetail.unverifiedNotice') }}
          </p>

          <section v-if="company.servicesOffered.length || company.serviceAreas.length || company.languagesSpoken.length" class="card stack">
            <div v-if="company.servicesOffered.length">
              <h2 class="panel-title">{{ $t('companies.services') }}</h2>
              <div class="tag-list"><span v-for="s in company.servicesOffered" :key="s" class="badge badge-primary">{{ s }}</span></div>
            </div>
            <div v-if="company.serviceAreas.length">
              <h2 class="panel-title">{{ $t('companies.serviceAreas') }}</h2>
              <div class="tag-list"><span v-for="a in company.serviceAreas" :key="a" class="badge">{{ a }}</span></div>
            </div>
            <div v-if="company.languagesSpoken.length">
              <h2 class="panel-title">{{ $t('companies.languages') }}</h2>
              <div class="tag-list"><span v-for="l in company.languagesSpoken" :key="l" class="badge">{{ l }}</span></div>
            </div>
          </section>

          <section class="stack">
            <div class="row">
              <h2>{{ $t('companyDetail.reviewsTitle') }}</h2>
              <span class="spacer" />
              <RouterLink to="/legal/reviews" class="text-small">{{ $t('companyDetail.reviewPolicy') }}</RouterLink>
            </div>

            <template v-if="company.status === 'approved'">
              <form v-if="auth.isAuthenticated && !company.isMine" class="card form" @submit.prevent="saveReview">
                <h3 class="panel-title">{{ myReview ? $t('companyDetail.yourReview') : $t('companyDetail.writeReview') }}</h3>
                <div class="field">
                  <span class="label">{{ $t('companyDetail.rating') }}</span>
                  <StarRating v-model="form.rating" editable :label="$t('companyDetail.rating')" />
                </div>
                <div class="field">
                  <label for="review-comment">{{ $t('companyDetail.comment') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
                  <textarea id="review-comment" v-model="form.comment" class="input" rows="3" maxlength="1000" :placeholder="$t('companyDetail.commentPlaceholder')" />
                </div>
                <p class="hint">{{ $t('companyDetail.reviewHint') }}</p>
                <div class="row">
                  <button v-if="myReview" type="button" class="btn btn-danger btn-sm" :disabled="saving" @click="deleteReview">{{ $t('companyDetail.deleteReview') }}</button>
                  <span class="spacer" />
                  <button type="submit" class="btn btn-primary" :disabled="saving || form.rating < 1">
                    {{ saving ? $t('common.saving') : myReview ? $t('companyDetail.update') : $t('companyDetail.submit') }}
                  </button>
                </div>
              </form>
              <p v-else-if="!auth.isAuthenticated" class="alert alert-info">
                <RouterLink :to="{ name: 'auth', query: { redirect: `/companies/${company.id}` } }">{{ $t('companyDetail.signInToReview') }}</RouterLink>
              </p>
            </template>

            <p v-if="!reviews.length" class="text-muted">{{ $t('companyDetail.noReviews') }}</p>
            <article v-for="review in reviews" :key="review.id" class="card review">
              <div class="row">
                <strong>{{ review.authorName }}</strong>
                <span v-if="review.isMine" class="badge badge-primary">{{ $t('companyDetail.you') }}</span>
                <span v-if="review.isVerifiedMove" class="badge badge-success" :title="$t('companyDetail.verifiedMoveHint')">✔ {{ $t('companyDetail.verifiedMove') }}</span>
                <StarRating :value="review.rating" />
                <span class="spacer" />
                <span class="text-small text-muted">{{ date(review.updatedAt ?? review.createdAt) }}</span>
              </div>
              <p v-if="review.comment" class="comment">{{ review.comment }}</p>
              <div v-if="auth.isAuthenticated && !review.isMine" class="row report-row">
                <span class="spacer" />
                <button type="button" class="btn btn-ghost btn-sm" @click="openReport(review)">⚑ {{ $t('companyDetail.report') }}</button>
              </div>
            </article>
            <PaginationBar :page="reviewPage" :page-count="reviewPageCount" @change="loadReviews" />
          </section>
        </div>

        <aside class="stack">
          <div class="card stack">
            <h2 class="panel-title">{{ $t('companyDetail.contact') }}</h2>
            <p v-if="company.startingPrice != null"><strong>{{ $t('companies.from', { price: currency(company.startingPrice) }) }}</strong></p>
            <a v-if="company.email" :href="`mailto:${company.email}`">✉️ {{ company.email }}</a>
            <a v-if="company.phone" :href="`tel:${company.phone.replace(/[^\d+]/g, '')}`">📞 {{ company.phone }}</a>
            <a v-if="safeWebsite" :href="safeWebsite" target="_blank" rel="noopener noreferrer nofollow ugc">🌐 {{ $t('companyDetail.website') }}</a>
            <p v-if="fullAddress" class="text-small">📍 {{ fullAddress }}</p>
            <p v-if="company.kvkNumber" class="text-small text-muted">KvK {{ company.kvkNumber }}</p>
          </div>

          <RouterLink v-if="canEdit" :to="`/companies/${company.id}/edit`" class="btn btn-secondary">{{ $t('companyDetail.editListing') }}</RouterLink>

          <div v-if="canClaim" class="card stack">
            <h2 class="panel-title">{{ $t('companyDetail.claimTitle') }}</h2>
            <p class="text-small">{{ $t('companyDetail.claimText') }}</p>
            <button v-if="auth.isAuthenticated" type="button" class="btn btn-secondary btn-sm" @click="claimOpen = true">{{ $t('companyDetail.claimButton') }}</button>
            <RouterLink v-else :to="{ name: 'auth', query: { redirect: `/companies/${company.id}` } }" class="btn btn-secondary btn-sm">
              {{ $t('companyDetail.claimButton') }}
            </RouterLink>
          </div>

          <p v-if="company.source === 'osm'" class="text-small text-muted">{{ $t('companies.osmAttribution') }}</p>
        </aside>
      </div>
    </AsyncState>

    <BaseModal :open="claimOpen" :title="$t('companyDetail.claimTitle')" @close="claimOpen = false">
      <form class="form" @submit.prevent="submitClaim">
        <p class="text-small">{{ $t('companyDetail.claimText') }}</p>
        <div class="form-row">
          <div class="field">
            <label for="claim-kvk">{{ $t('companyForm.kvkNumber') }}</label>
            <input id="claim-kvk" v-model="claim.kvkNumber" class="input" required inputmode="numeric" maxlength="12" pattern="[0-9 .]{8,12}" placeholder="12345678" />
          </div>
          <div class="field">
            <label for="claim-role">{{ $t('companyDetail.jobTitle') }}</label>
            <input id="claim-role" v-model="claim.jobTitle" class="input" required minlength="2" maxlength="100" autocomplete="organization-title" />
          </div>
        </div>
        <div class="field">
          <label for="claim-message">{{ $t('companyDetail.claimMessage') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
          <textarea id="claim-message" v-model="claim.message" class="input" rows="3" maxlength="1000" />
        </div>
        <div class="row">
          <span class="spacer" />
          <button type="button" class="btn btn-ghost" @click="claimOpen = false">{{ $t('common.cancel') }}</button>
          <button type="submit" class="btn btn-primary" :disabled="saving">{{ $t('companyDetail.claimSubmit') }}</button>
        </div>
      </form>
    </BaseModal>

    <BaseModal :open="reportTarget !== null" :title="$t('companyDetail.reportTitle')" @close="reportTarget = null">
      <form class="form" @submit.prevent="submitReport">
        <div class="field">
          <label for="report-reason">{{ $t('companyDetail.reportReason') }}</label>
          <select id="report-reason" v-model="report.reason" class="input">
            <option v-for="reason in REPORT_REASONS" :key="reason" :value="reason">{{ $t(`companyDetail.reasons.${reason}`) }}</option>
          </select>
        </div>
        <div class="field">
          <label for="report-details">{{ $t('companyDetail.reportDetails') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
          <textarea id="report-details" v-model="report.details" class="input" rows="3" maxlength="1000" />
        </div>
        <div class="row">
          <span class="spacer" />
          <button type="button" class="btn btn-ghost" @click="reportTarget = null">{{ $t('common.cancel') }}</button>
          <button type="submit" class="btn btn-danger" :disabled="saving">{{ $t('companyDetail.reportSubmit') }}</button>
        </div>
      </form>
    </BaseModal>
  </div>
</template>

<style scoped>
.layout {
  display: grid;
  gap: var(--space-xl);
  margin-top: var(--space-lg);
}

.stack-sm {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}

.lead {
  font-size: var(--font-size-lg);
}

.review {
  padding: var(--space-md) var(--space-lg);
}

.comment {
  margin-top: var(--space-xs);
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.report-row {
  margin-top: var(--space-2xs);
}

@media (min-width: 960px) {
  .layout {
    grid-template-columns: 2fr 1fr;
    align-items: start;
  }
}
</style>

<script setup lang="ts">
import { computed, reactive, ref, watch } from 'vue'
import { RouterLink } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { companyApi, type Company, type Review } from '@/services/api'
import { getErrorMessage, getErrorStatus } from '@/services/http'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import AsyncState from '@/components/AsyncState.vue'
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

const myReview = computed(() => reviews.value.find((r) => r.isMine) ?? null)
/** Only render http(s) links; the API validates this too (defence in depth). */
const safeWebsite = computed(() => (company.value?.website && /^https?:\/\//i.test(company.value.website) ? company.value.website : null))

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

watch(() => props.id, load, { immediate: true })
</script>

<template>
  <div class="container section">
    <RouterLink to="/companies" class="btn btn-ghost btn-sm">← {{ $t('companyDetail.backToList') }}</RouterLink>

    <AsyncState :loading="loading" :error="error" @retry="load">
      <div v-if="company" class="layout">
        <div class="stack">
          <header>
            <h1>{{ company.name }}</h1>
            <div class="row rating">
              <StarRating :value="company.averageRating ?? 0" />
              <strong v-if="company.averageRating != null">{{ decimal(company.averageRating) }}</strong>
              <span class="text-muted">{{ $t('companies.reviews', company.reviewCount) }}</span>
            </div>
            <p v-if="company.description" class="lead">{{ company.description }}</p>
          </header>

          <section class="card stack">
            <div>
              <h2 class="panel-title">{{ $t('companies.services') }}</h2>
              <div class="tag-list"><span v-for="s in company.servicesOffered" :key="s" class="badge badge-primary">{{ s }}</span></div>
            </div>
            <div>
              <h2 class="panel-title">{{ $t('companies.serviceAreas') }}</h2>
              <div class="tag-list"><span v-for="a in company.serviceAreas" :key="a" class="badge">{{ a }}</span></div>
            </div>
            <div>
              <h2 class="panel-title">{{ $t('companies.languages') }}</h2>
              <div class="tag-list"><span v-for="l in company.languagesSpoken" :key="l" class="badge">{{ l }}</span></div>
            </div>
          </section>

          <section class="stack">
            <h2>{{ $t('companyDetail.reviewsTitle') }}</h2>

            <form v-if="auth.isAuthenticated" class="card form" @submit.prevent="saveReview">
              <h3 class="panel-title">{{ myReview ? $t('companyDetail.yourReview') : $t('companyDetail.writeReview') }}</h3>
              <div class="field">
                <span class="label">{{ $t('companyDetail.rating') }}</span>
                <StarRating v-model="form.rating" editable :label="$t('companyDetail.rating')" />
              </div>
              <div class="field">
                <label for="review-comment">{{ $t('companyDetail.comment') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
                <textarea id="review-comment" v-model="form.comment" class="input" rows="3" maxlength="1000" :placeholder="$t('companyDetail.commentPlaceholder')" />
              </div>
              <div class="row">
                <button v-if="myReview" type="button" class="btn btn-danger btn-sm" :disabled="saving" @click="deleteReview">{{ $t('companyDetail.deleteReview') }}</button>
                <span class="spacer" />
                <button type="submit" class="btn btn-primary" :disabled="saving || form.rating < 1">
                  {{ saving ? $t('common.saving') : myReview ? $t('companyDetail.update') : $t('companyDetail.submit') }}
                </button>
              </div>
            </form>
            <p v-else class="alert alert-info">
              <RouterLink :to="{ name: 'auth', query: { redirect: `/companies/${company.id}` } }">{{ $t('companyDetail.signInToReview') }}</RouterLink>
            </p>

            <p v-if="!reviews.length" class="text-muted">{{ $t('companyDetail.noReviews') }}</p>
            <article v-for="review in reviews" :key="review.id" class="card review">
              <div class="row">
                <strong>{{ review.authorName }}</strong>
                <span v-if="review.isMine" class="badge badge-primary">{{ $t('companyDetail.you') }}</span>
                <StarRating :value="review.rating" />
                <span class="spacer" />
                <span class="text-small text-muted">{{ date(review.updatedAt ?? review.createdAt) }}</span>
              </div>
              <p v-if="review.comment" class="comment">{{ review.comment }}</p>
            </article>
            <PaginationBar :page="reviewPage" :page-count="reviewPageCount" @change="loadReviews" />
          </section>
        </div>

        <aside class="stack">
          <div class="card stack">
            <h2 class="panel-title">{{ $t('companyDetail.contact') }}</h2>
            <p v-if="company.startingPrice != null"><strong>{{ $t('companies.from', { price: currency(company.startingPrice) }) }}</strong></p>
            <a v-if="company.email" :href="`mailto:${company.email}`">✉️ {{ company.email }}</a>
            <a v-if="company.phone" :href="`tel:${company.phone.replace(/\s+/g, '')}`">📞 {{ company.phone }}</a>
            <a v-if="safeWebsite" :href="safeWebsite" target="_blank" rel="noopener noreferrer nofollow">🌐 {{ $t('companyDetail.website') }}</a>
            <p v-if="company.address" class="text-small">📍 {{ company.address }}</p>
          </div>
          <p class="text-small text-muted">{{ $t('companies.demoNotice') }}</p>
        </aside>
      </div>
    </AsyncState>
  </div>
</template>

<style scoped>
.layout {
  display: grid;
  gap: var(--space-xl);
  margin-top: var(--space-lg);
}

.rating {
  margin: var(--space-xs) 0;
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

@media (min-width: 960px) {
  .layout {
    grid-template-columns: 2fr 1fr;
    align-items: start;
  }
}
</style>

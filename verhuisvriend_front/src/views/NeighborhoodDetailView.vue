<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { RouterLink, useRouter } from 'vue-router'
import { neighborhoodApi, type Neighborhood } from '@/services/api'
import { getErrorMessage, getErrorStatus } from '@/services/http'
import { useFormat } from '@/composables/useFormat'
import { useI18n } from 'vue-i18n'
import AsyncState from '@/components/AsyncState.vue'
import NeighborhoodCard from '@/components/NeighborhoodCard.vue'
import NeighborhoodMap, { type MapPoint } from '@/components/NeighborhoodMap.vue'
import StarRating from '@/components/StarRating.vue'

const props = defineProps<{ id: string }>()
const router = useRouter()
const { t } = useI18n()
const { currency, decimal } = useFormat()

const neighborhood = ref<Neighborhood | null>(null)
const nearby = ref<Neighborhood[]>([])
const loading = ref(true)
const error = ref<string | null>(null)

const toPoint = (n: Neighborhood): MapPoint => ({ id: n.id, name: n.name, subtitle: n.city, latitude: n.latitude, longitude: n.longitude })
const center = computed(() => (neighborhood.value ? toPoint(neighborhood.value) : null))
const others = computed(() => nearby.value.map(toPoint))

const scores = computed(() => {
  const n = neighborhood.value
  if (!n) return []
  return [
    { label: t('neighborhoodDetail.studentRating'), value: n.studentRating },
    { label: t('neighborhoodDetail.safety'), value: n.safetyRating },
    { label: t('neighborhoodDetail.transport'), value: n.transportScore },
  ].filter((s): s is { label: string; value: number } => s.value != null)
})

async function load() {
  loading.value = true
  error.value = null
  nearby.value = []
  try {
    neighborhood.value = await neighborhoodApi.get(props.id)
    document.title = `${neighborhood.value.name} · VerhuisVriend`
    nearby.value = await neighborhoodApi
      .nearby(neighborhood.value.latitude, neighborhood.value.longitude, 15, neighborhood.value.id)
      .catch(() => [])
  } catch (err) {
    neighborhood.value = null
    error.value = getErrorStatus(err) === 404 ? t('neighborhoodDetail.notFound') : getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

watch(() => props.id, load, { immediate: true })
</script>

<template>
  <div>
    <AsyncState :loading="loading" :error="error" @retry="load">
      <template v-if="neighborhood && center">
        <section class="detail-header">
          <div class="container">
            <button type="button" class="btn btn-ghost btn-sm back" @click="router.back()">← {{ $t('neighborhoodDetail.back') }}</button>
            <h1>{{ neighborhood.name }}</h1>
            <p class="city">{{ neighborhood.city }}, Nederland</p>
            <div class="row">
              <RouterLink :to="{ path: '/plan', query: { neighborhood: neighborhood.id } }" class="btn btn-primary">
                {{ $t('neighborhoodDetail.planHere') }}
              </RouterLink>
            </div>
          </div>
        </section>

        <div class="container layout">
          <div class="main stack">
            <section>
              <h2 class="panel-title">{{ $t('neighborhoodDetail.location') }}</h2>
              <NeighborhoodMap :center="center" :others="others" :zoom="13" @select="router.push(`/neighborhoods/${$event}`)" />
            </section>

            <section v-if="neighborhood.description" class="card">
              <h2 class="panel-title">{{ $t('neighborhoodDetail.about') }}</h2>
              <p>{{ neighborhood.description }}</p>
            </section>

            <section v-if="neighborhood.amenities.length || neighborhood.tags.length" class="card stack">
              <div v-if="neighborhood.amenities.length">
                <h2 class="panel-title">{{ $t('neighborhoodDetail.amenities') }}</h2>
                <div class="tag-list">
                  <span v-for="a in neighborhood.amenities" :key="a" class="badge">{{ a }}</span>
                </div>
              </div>
              <div v-if="neighborhood.tags.length">
                <h2 class="panel-title">{{ $t('neighborhoodDetail.tags') }}</h2>
                <div class="tag-list">
                  <span v-for="tag in neighborhood.tags" :key="tag" class="badge badge-primary">{{ tag }}</span>
                </div>
              </div>
            </section>
          </div>

          <aside class="side stack">
            <div v-if="neighborhood.averageRent != null" class="card">
              <p class="text-small">{{ $t('neighborhoodDetail.averageRent') }}</p>
              <p class="big">{{ currency(neighborhood.averageRent) }}<span class="text-muted text-small">{{ $t('common.perMonth') }}</span></p>
            </div>
            <div v-if="neighborhood.universityDistance != null" class="card">
              <p class="text-small">{{ $t('neighborhoodDetail.universityDistance') }}</p>
              <p class="big">{{ decimal(neighborhood.universityDistance) }} <span class="text-muted text-small">{{ $t('common.km') }}</span></p>
            </div>
            <div v-if="scores.length" class="card stack">
              <div v-for="score in scores" :key="score.label" class="score">
                <span class="text-small">{{ score.label }}</span>
                <span class="row">
                  <StarRating :value="score.value" />
                  <strong>{{ decimal(score.value) }}</strong>
                </span>
              </div>
            </div>
          </aside>
        </div>

        <section v-if="nearby.length" class="section">
          <div class="container">
            <h2 class="panel-title">{{ $t('neighborhoodDetail.nearby') }}</h2>
            <div class="grid grid-3">
              <NeighborhoodCard v-for="n in nearby.slice(0, 3)" :key="n.id" :neighborhood="n" />
            </div>
          </div>
        </section>
      </template>
    </AsyncState>

    <div v-if="error && !loading" class="text-center">
      <RouterLink to="/neighborhoods" class="btn btn-ghost">{{ $t('neighborhoodDetail.backToList') }}</RouterLink>
    </div>
  </div>
</template>

<style scoped>
.detail-header {
  padding: var(--space-xl) 0 var(--space-2xl);
  background:
    radial-gradient(ellipse at top left, rgba(10, 132, 255, 0.25), transparent 60%),
    var(--color-background-soft);
  border-bottom: 1px solid var(--color-border);
  margin-bottom: var(--space-xl);
}

.back {
  margin-bottom: var(--space-md);
}

.city {
  font-size: var(--font-size-lg);
  margin: var(--space-2xs) 0 var(--space-lg);
}

.layout {
  display: grid;
  gap: var(--space-xl);
}

.big {
  font-size: var(--font-size-3xl);
  font-weight: var(--font-weight-bold);
  color: var(--color-text);
}

.score {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: var(--space-sm);
}

@media (min-width: 960px) {
  .layout {
    grid-template-columns: 2fr 1fr;
  }
}
</style>

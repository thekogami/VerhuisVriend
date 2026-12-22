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

const props = defineProps<{ id: string }>()
const router = useRouter()
const { t } = useI18n()
const { currency, decimal, integer } = useFormat()

const neighborhood = ref<Neighborhood | null>(null)
const nearby = ref<Neighborhood[]>([])
const loading = ref(true)
const error = ref<string | null>(null)

const toPoint = (n: Neighborhood): MapPoint => ({ id: n.id, name: n.name, subtitle: n.municipality, latitude: n.latitude, longitude: n.longitude })
const center = computed(() => (neighborhood.value ? toPoint(neighborhood.value) : null))
const others = computed(() => nearby.value.map(toPoint))

interface Figure {
  label: string
  value: string
}

const pct = (value?: number) => (value == null ? null : `${value}%`)
const km = (value?: number) => (value == null ? null : `${decimal(value)} ${t('common.km')}`)
const present = (figures: { label: string; value: string | null }[]): Figure[] =>
  figures.filter((f): f is Figure => f.value != null)

const housing = computed(() => {
  const n = neighborhood.value
  if (!n) return []
  return present([
    { label: t('neighborhoodDetail.homeValue'), value: n.averageHomeValue != null ? currency(n.averageHomeValue) : null },
    { label: t('neighborhoodDetail.rentalHomes'), value: pct(n.rentalHomesPercentage) },
    { label: t('neighborhoodDetail.ownerOccupied'), value: pct(n.ownerOccupiedPercentage) },
  ])
})

const people = computed(() => {
  const n = neighborhood.value
  if (!n) return []
  return present([
    { label: t('neighborhoodDetail.population'), value: n.population != null ? integer(n.population) : null },
    {
      label: t('neighborhoodDetail.density'),
      value: n.populationDensity != null ? `${integer(n.populationDensity)} ${t('neighborhoodDetail.densityUnit')}` : null,
    },
    { label: t('neighborhoodDetail.singleHouseholds'), value: pct(n.singlePersonHouseholdsPercentage) },
    { label: t('neighborhoodDetail.age15to24'), value: pct(n.age15To24Percentage) },
    { label: t('neighborhoodDetail.age25to44'), value: pct(n.age25To44Percentage) },
  ])
})

const distances = computed(() => {
  const n = neighborhood.value
  if (!n) return []
  return present([
    { label: t('neighborhoodDetail.trainStation'), value: km(n.trainStationKm) },
    { label: t('neighborhoodDetail.supermarket'), value: km(n.supermarketKm) },
    { label: t('neighborhoodDetail.gp'), value: km(n.generalPractitionerKm) },
    { label: t('neighborhoodDetail.primarySchool'), value: km(n.primarySchoolKm) },
    { label: t('neighborhoodDetail.daycare'), value: km(n.daycareKm) },
  ])
})

async function load() {
  loading.value = true
  error.value = null
  nearby.value = []
  try {
    neighborhood.value = await neighborhoodApi.get(props.id)
    document.title = `${neighborhood.value.name} · VerhuisVriend`
    nearby.value = await neighborhoodApi
      .nearby(neighborhood.value.latitude, neighborhood.value.longitude, 3, neighborhood.value.id)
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
            <p class="city">{{ neighborhood.municipality }} · <span class="text-muted">{{ neighborhood.code }}</span></p>
            <div class="row">
              <RouterLink :to="{ path: '/plan', query: { neighborhood: neighborhood.id } }" class="btn btn-primary">
                {{ $t('neighborhoodDetail.planHere') }}
              </RouterLink>
              <RouterLink :to="{ path: '/companies', query: { city: neighborhood.municipality } }" class="btn btn-ghost">
                {{ $t('neighborhoodDetail.moversHere') }}
              </RouterLink>
            </div>
          </div>
        </section>

        <div class="container layout">
          <div class="main stack">
            <section>
              <h2 class="panel-title">{{ $t('neighborhoodDetail.location') }}</h2>
              <NeighborhoodMap :center="center" :others="others" :zoom="14" @select="router.push(`/neighborhoods/${$event}`)" />
            </section>

            <section v-if="neighborhood.description" class="card">
              <h2 class="panel-title">{{ $t('neighborhoodDetail.about') }}</h2>
              <p>{{ neighborhood.description }}</p>
            </section>

            <section v-if="housing.length" class="card stack">
              <h2 class="panel-title">{{ $t('neighborhoodDetail.housing') }}</h2>
              <div class="figure-grid">
                <div v-for="f in housing" :key="f.label" class="figure">
                  <span class="figure-label">{{ f.label }}</span>
                  <span class="figure-value">{{ f.value }}</span>
                </div>
              </div>
            </section>

            <section v-if="people.length" class="card stack">
              <h2 class="panel-title">{{ $t('neighborhoodDetail.people') }}</h2>
              <div class="figure-grid">
                <div v-for="f in people" :key="f.label" class="figure">
                  <span class="figure-label">{{ f.label }}</span>
                  <span class="figure-value">{{ f.value }}</span>
                </div>
              </div>
            </section>
          </div>

          <aside class="side stack">
            <div v-if="distances.length" class="card stack">
              <h2 class="panel-title">{{ $t('neighborhoodDetail.distances') }}</h2>
              <dl class="distances">
                <template v-for="f in distances" :key="f.label">
                  <dt>{{ f.label }}</dt>
                  <dd>{{ f.value }}</dd>
                </template>
              </dl>
            </div>
            <p class="text-small text-muted">
              {{ $t('neighborhoodDetail.source', { source: neighborhood.dataSource }) }}
              <RouterLink to="/legal/attributions">{{ $t('footer.attributions') }}</RouterLink>
            </p>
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

.distances {
  display: grid;
  grid-template-columns: 1fr auto;
  gap: var(--space-xs) var(--space-md);
}

.distances dd {
  font-weight: var(--font-weight-semibold);
  color: var(--color-text);
  text-align: right;
}

@media (min-width: 960px) {
  .layout {
    grid-template-columns: 2fr 1fr;
  }
}
</style>

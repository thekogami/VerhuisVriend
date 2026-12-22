<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { RouterLink } from 'vue-router'
import { companyApi, neighborhoodApi, type Neighborhood } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useAuthStore } from '@/stores/auth'
import { useFormat } from '@/composables/useFormat'
import AsyncState from '@/components/AsyncState.vue'
import NeighborhoodCard from '@/components/NeighborhoodCard.vue'

const auth = useAuthStore()
const { integer } = useFormat()
const featured = ref<Neighborhood[]>([])
const stats = ref<{ neighborhoods: number; municipalities: number; companies: number } | null>(null)
const loading = ref(true)
const error = ref<string | null>(null)

async function load() {
  loading.value = true
  error.value = null
  try {
    // Districts closest to a train station: a useful, data-driven starting point.
    const [nearStation, municipalities, companies] = await Promise.all([
      neighborhoodApi.list({ sort: 'station', per: 6 }),
      neighborhoodApi.municipalities(),
      companyApi.list({ per: 1 }),
    ])
    featured.value = nearStation.items
    stats.value = {
      neighborhoods: nearStation.metadata.total,
      municipalities: municipalities.length,
      companies: companies.metadata.total,
    }
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

const features = [
  { icon: '🗺️', key: 'maps' },
  { icon: '⭐', key: 'companies' },
  { icon: '✅', key: 'planning' },
  { icon: '📊', key: 'budget' },
  { icon: '🌍', key: 'multilingual' },
  { icon: '🔒', key: 'secure' },
]

onMounted(load)
</script>

<template>
  <div>
    <section class="hero">
      <div class="container hero-content">
        <h1 class="hero-title">{{ $t('home.hero.title') }}</h1>
        <p class="hero-subtitle">{{ $t('home.hero.subtitle') }}</p>
        <div class="row hero-actions">
          <RouterLink to="/neighborhoods" class="btn btn-primary btn-lg">{{ $t('home.hero.explore') }}</RouterLink>
          <RouterLink to="/plan" class="btn btn-ghost btn-lg">{{ $t('home.hero.plan') }}</RouterLink>
        </div>
      </div>
    </section>

    <section v-if="stats && stats.neighborhoods > 0" class="stats container" :aria-label="$t('home.stats.label')">
      <div class="stat">
        <strong>{{ integer(stats.neighborhoods) }}</strong>
        <span>{{ $t('home.stats.neighborhoods') }}</span>
      </div>
      <div class="stat">
        <strong>{{ integer(stats.municipalities) }}</strong>
        <span>{{ $t('home.stats.municipalities') }}</span>
      </div>
      <div class="stat">
        <strong>{{ integer(stats.companies) }}</strong>
        <span>{{ $t('home.stats.companies') }}</span>
      </div>
    </section>

    <section class="section">
      <div class="container">
        <header class="section-header">
          <h2>{{ $t('home.neighborhoods.title') }}</h2>
          <p>{{ $t('home.neighborhoods.subtitle') }}</p>
        </header>

        <AsyncState :loading="loading" :error="error" :empty="!featured.length" :empty-text="$t('home.neighborhoods.empty')" @retry="load">
          <div class="grid grid-3">
            <NeighborhoodCard v-for="n in featured" :key="n.id" :neighborhood="n" />
          </div>
          <div class="text-center section-footer">
            <RouterLink to="/neighborhoods" class="btn btn-secondary">{{ $t('home.neighborhoods.viewAll') }}</RouterLink>
          </div>
        </AsyncState>
      </div>
    </section>

    <section class="section features">
      <div class="container">
        <header class="section-header">
          <h2>{{ $t('home.features.title') }}</h2>
          <p>{{ $t('home.features.subtitle') }}</p>
        </header>
        <div class="grid grid-3">
          <div v-for="feature in features" :key="feature.key" class="feature">
            <div class="feature-icon" aria-hidden="true">{{ feature.icon }}</div>
            <h3>{{ $t(`home.features.${feature.key}.title`) }}</h3>
            <p>{{ $t(`home.features.${feature.key}.description`) }}</p>
          </div>
        </div>
      </div>
    </section>

    <section class="cta">
      <div class="container text-center">
        <h2>{{ $t('home.cta.title') }}</h2>
        <p>{{ $t('home.cta.subtitle') }}</p>
        <RouterLink :to="auth.isAuthenticated ? '/plan' : '/auth?mode=register'" class="btn btn-lg cta-button">{{ $t('home.cta.button') }}</RouterLink>
      </div>
    </section>
  </div>
</template>

<style scoped>
.hero {
  padding: var(--space-3xl) 0 var(--space-2xl);
  text-align: center;
  background:
    radial-gradient(ellipse at top, rgba(10, 132, 255, 0.18), transparent 60%),
    var(--color-background);
}

.hero-content {
  max-width: 820px;
}

.hero-title {
  font-size: clamp(2.5rem, 6vw, 4.25rem);
  margin-bottom: var(--space-md);
  background: linear-gradient(135deg, #fff 30%, var(--color-primary-hover));
  -webkit-background-clip: text;
  background-clip: text;
  -webkit-text-fill-color: transparent;
}

.hero-subtitle {
  font-size: var(--font-size-xl);
  margin-bottom: var(--space-xl);
}

.hero-actions {
  justify-content: center;
}

.stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: var(--space-md);
  padding-top: var(--space-lg);
  padding-bottom: var(--space-lg);
}

.stat {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
}

.stat strong {
  font-size: var(--font-size-4xl);
  color: var(--color-primary-hover);
  line-height: 1.1;
}

.stat span {
  font-size: var(--font-size-sm);
  color: var(--color-text-soft);
}

.section-header {
  text-align: center;
  margin-bottom: var(--space-2xl);
}

.section-header p {
  font-size: var(--font-size-lg);
  margin-top: var(--space-xs);
}

.section-footer {
  margin-top: var(--space-xl);
}

.features {
  background: var(--color-background-soft);
}

.feature {
  text-align: center;
  padding: var(--space-md);
}

.feature-icon {
  font-size: 2.5rem;
  margin-bottom: var(--space-sm);
}

.feature h3 {
  margin-bottom: var(--space-xs);
}

.cta {
  padding: var(--space-3xl) 0;
  background: linear-gradient(135deg, var(--color-primary), #0050b3);
}

.cta h2 {
  color: #fff;
}

.cta p {
  color: rgba(255, 255, 255, 0.9);
  font-size: var(--font-size-lg);
  margin: var(--space-sm) auto var(--space-xl);
  max-width: 600px;
}

.cta-button {
  background: #fff;
  color: var(--color-primary);
}

.cta-button:hover {
  background: rgba(255, 255, 255, 0.9);
  color: var(--color-primary);
}
</style>

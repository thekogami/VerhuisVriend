<script setup lang="ts">
import { RouterLink } from 'vue-router'
import type { Neighborhood } from '@/services/api'
import { useFormat } from '@/composables/useFormat'

defineProps<{ neighborhood: Neighborhood }>()
const { currency, decimal, integer } = useFormat()
</script>

<template>
  <RouterLink :to="`/neighborhoods/${neighborhood.id}`" class="card neighborhood-card">
    <div>
      <h3 class="card-title">{{ neighborhood.name }}</h3>
      <p class="card-subtitle">{{ neighborhood.municipality }}</p>
    </div>

    <div class="stat-list">
      <span v-if="neighborhood.averageHomeValue != null" :title="$t('neighborhoodDetail.homeValue')">🏠 {{ currency(neighborhood.averageHomeValue) }}</span>
      <span v-if="neighborhood.trainStationKm != null" :title="$t('neighborhoodDetail.trainStation')">🚆 {{ decimal(neighborhood.trainStationKm) }} {{ $t('common.km') }}</span>
      <span v-if="neighborhood.population != null" :title="$t('neighborhoodDetail.population')">👥 {{ integer(neighborhood.population) }}</span>
      <span v-if="neighborhood.distanceKm != null">📍 {{ $t('neighborhoodDetail.away', { distance: decimal(neighborhood.distanceKm) }) }}</span>
    </div>

    <p v-if="neighborhood.description" class="description">{{ neighborhood.description }}</p>
    <p v-if="neighborhood.rentalHomesPercentage != null" class="text-small text-muted">
      {{ $t('neighborhoodDetail.rentalShare', { pct: neighborhood.rentalHomesPercentage }) }}
    </p>
  </RouterLink>
</template>

<style scoped>
.neighborhood-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
  height: 100%;
}

.description {
  font-size: var(--font-size-sm);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
</style>

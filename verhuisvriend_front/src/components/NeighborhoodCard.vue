<script setup lang="ts">
import { RouterLink } from 'vue-router'
import type { Neighborhood } from '@/services/api'
import { useFormat } from '@/composables/useFormat'
import StarRating from './StarRating.vue'

defineProps<{ neighborhood: Neighborhood }>()
const { currency, decimal } = useFormat()
</script>

<template>
  <RouterLink :to="`/neighborhoods/${neighborhood.id}`" class="card neighborhood-card">
    <div class="head">
      <div>
        <h3 class="card-title">{{ neighborhood.name }}</h3>
        <p class="card-subtitle">{{ neighborhood.city }}</p>
      </div>
      <div v-if="neighborhood.studentRating != null" class="rating">
        <StarRating :value="neighborhood.studentRating" />
        <span>{{ decimal(neighborhood.studentRating) }}</span>
      </div>
    </div>

    <div class="stat-list">
      <span v-if="neighborhood.averageRent != null">💶 {{ currency(neighborhood.averageRent) }}{{ $t('common.perMonth') }}</span>
      <span v-if="neighborhood.universityDistance != null">🎓 {{ decimal(neighborhood.universityDistance) }} {{ $t('common.km') }}</span>
      <span v-if="neighborhood.distanceKm != null">📍 {{ $t('neighborhoodDetail.away', { distance: decimal(neighborhood.distanceKm) }) }}</span>
    </div>

    <p v-if="neighborhood.description" class="description">{{ neighborhood.description }}</p>

    <div v-if="neighborhood.tags.length" class="tag-list">
      <span v-for="tag in neighborhood.tags.slice(0, 3)" :key="tag" class="badge badge-primary">{{ tag }}</span>
    </div>
  </RouterLink>
</template>

<style scoped>
.neighborhood-card {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
  height: 100%;
}

.head {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: var(--space-sm);
}

.rating {
  display: flex;
  align-items: center;
  gap: var(--space-2xs);
  font-size: var(--font-size-sm);
  font-weight: var(--font-weight-semibold);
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

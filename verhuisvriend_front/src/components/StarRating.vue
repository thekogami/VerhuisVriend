<script setup lang="ts">
/**
 * Read-only star display, or an accessible radio-group input when `editable`.
 */
const props = withDefaults(defineProps<{ value?: number | null; editable?: boolean; label?: string }>(), {
  value: 0,
  editable: false,
  label: '',
})
const model = defineModel<number>({ default: 0 })

const stars = [1, 2, 3, 4, 5]
const filled = (star: number) => (props.editable ? model.value : (props.value ?? 0)) >= star - 0.25
</script>

<template>
  <div v-if="editable" class="stars editable" role="radiogroup" :aria-label="label">
    <label v-for="star in stars" :key="star" :class="{ on: filled(star) }">
      <input v-model="model" type="radio" class="sr-only" :value="star" :name="`rating-${label}`" />
      <span aria-hidden="true">★</span>
      <span class="sr-only">{{ star }} / 5</span>
    </label>
  </div>
  <span v-else class="stars" :aria-label="`${(value ?? 0).toFixed(1)} / 5`" role="img">
    <span v-for="star in stars" :key="star" :class="{ on: filled(star) }" aria-hidden="true">★</span>
  </span>
</template>

<style scoped>
.stars {
  display: inline-flex;
  gap: 2px;
  color: var(--color-border-hover);
  line-height: 1;
}

.on {
  color: var(--color-warning);
}

.editable {
  font-size: 1.75rem;
}

.editable label {
  cursor: pointer;
  transition: transform var(--transition-fast);
}

.editable label:hover {
  transform: scale(1.15);
}

.editable label:focus-within {
  box-shadow: var(--focus-ring);
  border-radius: var(--radius-sm);
}
</style>

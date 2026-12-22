<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
// Bundle the marker images locally instead of hot-linking a CDN (works with a strict CSP).
import markerIcon from 'leaflet/dist/images/marker-icon.png'
import markerIcon2x from 'leaflet/dist/images/marker-icon-2x.png'
import markerShadow from 'leaflet/dist/images/marker-shadow.png'

export interface MapPoint {
  id: string
  name: string
  subtitle?: string
  latitude: number
  longitude: number
}

const props = withDefaults(defineProps<{ center: MapPoint; others?: MapPoint[]; zoom?: number }>(), {
  others: () => [],
  zoom: 14,
})
const emit = defineEmits<{ select: [id: string] }>()

const icon = L.icon({
  iconUrl: markerIcon,
  iconRetinaUrl: markerIcon2x,
  shadowUrl: markerShadow,
  iconSize: [25, 41],
  iconAnchor: [12, 41],
  popupAnchor: [1, -34],
  shadowSize: [41, 41],
})
const secondaryIcon = L.icon({ ...icon.options, className: 'secondary-marker' })

const container = ref<HTMLElement | null>(null)
let map: L.Map | null = null
let layer: L.LayerGroup | null = null

/** Builds popup content with DOM APIs (textContent), never by interpolating HTML strings. */
function popupContent(point: MapPoint): HTMLElement {
  const wrapper = document.createElement('div')
  const title = document.createElement('strong')
  title.textContent = point.name
  wrapper.appendChild(title)
  if (point.subtitle) {
    wrapper.appendChild(document.createElement('br'))
    wrapper.appendChild(document.createTextNode(point.subtitle))
  }
  return wrapper
}

function render() {
  if (!map || !layer) return
  layer.clearLayers()

  const main = L.marker([props.center.latitude, props.center.longitude], { icon, title: props.center.name })
  main.bindPopup(popupContent(props.center)).addTo(layer)

  for (const point of props.others) {
    L.marker([point.latitude, point.longitude], { icon: secondaryIcon, title: point.name })
      .bindTooltip(point.name)
      .on('click', () => emit('select', point.id))
      .addTo(layer)
  }

  map.setView([props.center.latitude, props.center.longitude], props.zoom)
  main.openPopup()
}

onMounted(() => {
  if (!container.value) return
  map = L.map(container.value, { scrollWheelZoom: false })
  L.tileLayer(import.meta.env.VITE_MAP_TILE_URL || 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    // Required by the ODbL / OSM tile usage policy. Static string, never user input.
    attribution:
      import.meta.env.VITE_MAP_ATTRIBUTION ||
      '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener noreferrer">OpenStreetMap</a> contributors',
    maxZoom: 19,
  }).addTo(map)
  layer = L.layerGroup().addTo(map)
  render()
})

watch(() => [props.center, props.others], render)

onBeforeUnmount(() => {
  map?.remove()
  map = null
  layer = null
})
</script>

<template>
  <div ref="container" class="map" role="region" :aria-label="center.name" />
</template>

<style scoped>
.map {
  width: 100%;
  height: 420px;
  border-radius: var(--radius-xl);
  overflow: hidden;
  border: 1px solid var(--color-border);
  background: var(--color-surface);
}

.map :deep(.secondary-marker) {
  filter: hue-rotate(140deg) saturate(0.7);
  opacity: 0.85;
}

.map :deep(.leaflet-popup-content-wrapper),
.map :deep(.leaflet-popup-tip) {
  background: var(--color-surface-raised);
  color: var(--color-text);
}

@media (max-width: 768px) {
  .map {
    height: 320px;
  }
}
</style>

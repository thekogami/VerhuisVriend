<script setup lang="ts">
withDefaults(defineProps<{ size?: number }>(), { size: 32 })
</script>

<template>
  <svg :width="size" :height="size" viewBox="0 0 32 32" fill="none" aria-hidden="true">
    <rect width="32" height="32" rx="8" fill="var(--color-primary)" />
    <path d="M16 7L24 14H21V24H11V14H8L16 7Z" fill="white" />
    <rect x="14" y="18" width="4" height="6" rx="1" fill="var(--color-primary)" />
  </svg>
</template>

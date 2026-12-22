<script setup lang="ts">
import { RouterView } from 'vue-router'
import AppHeader from '@/components/AppHeader.vue'
import AppFooter from '@/components/AppFooter.vue'
import ToastContainer from '@/components/ToastContainer.vue'
</script>

<template>
  <a class="skip-link" href="#main">{{ $t('nav.skipToContent') }}</a>
  <AppHeader />
  <main id="main" class="app-main" tabindex="-1">
    <RouterView />
  </main>
  <AppFooter />
  <ToastContainer />
</template>

<style scoped>
.app-main {
  flex: 1;
  outline: none;
}
</style>

<script setup lang="ts">
import { ref, watch } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import LanguageSelector from './LanguageSelector.vue'
import AppLogo from './AppLogo.vue'

const auth = useAuthStore()
const toast = useToastStore()
const router = useRouter()
const route = useRoute()
const { t } = useI18n()
const mobileMenuOpen = ref(false)

const links = [
  { to: '/', label: 'nav.home' },
  { to: '/neighborhoods', label: 'nav.neighborhoods' },
  { to: '/companies', label: 'nav.companies' },
  { to: '/plan', label: 'nav.planMove' },
]

// Close the mobile menu on navigation.
watch(() => route.fullPath, () => (mobileMenuOpen.value = false))

async function handleLogout() {
  await auth.logout()
  toast.info(t('auth.signedOut'))
  router.push('/')
}
</script>

<template>
  <header class="navbar">
    <div class="container navbar-content">
      <RouterLink to="/" class="logo" aria-label="VerhuisVriend home">
        <AppLogo />
        <span>VerhuisVriend</span>
      </RouterLink>

      <nav class="nav-links" :aria-label="t('nav.home')">
        <RouterLink v-for="link in links" :key="link.to" :to="link.to" :exact-active-class="link.to === '/' ? 'active' : ''" :active-class="link.to === '/' ? '' : 'active'">
          {{ t(link.label) }}
        </RouterLink>
      </nav>

      <div class="nav-actions">
        <LanguageSelector />
        <RouterLink v-if="!auth.isAuthenticated" to="/auth" class="btn btn-primary btn-sm">
          {{ t('nav.signIn') }}
        </RouterLink>
        <template v-else>
          <RouterLink v-if="auth.isAdmin" to="/admin" class="btn btn-ghost btn-sm">{{ t('nav.admin') }}</RouterLink>
          <RouterLink to="/dashboard" class="btn btn-secondary btn-sm">{{ t('nav.dashboard') }}</RouterLink>
          <RouterLink to="/account" class="icon-btn" :aria-label="t('nav.account')" :title="t('nav.account')">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
              <circle cx="12" cy="8" r="4" />
              <path d="M4 21c0-4 4-6 8-6s8 2 8 6" />
            </svg>
          </RouterLink>
          <button class="btn btn-ghost btn-sm" type="button" @click="handleLogout">{{ t('nav.logout') }}</button>
        </template>
      </div>

      <button
        class="icon-btn mobile-toggle"
        type="button"
        :aria-label="t('nav.toggleMenu')"
        :aria-expanded="mobileMenuOpen"
        aria-controls="mobile-nav"
        @click="mobileMenuOpen = !mobileMenuOpen"
      >
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
          <path v-if="!mobileMenuOpen" d="M4 6h16M4 12h16M4 18h16" />
          <path v-else d="M6 18L18 6M6 6l12 12" />
        </svg>
      </button>
    </div>

    <Transition name="slide">
      <nav v-if="mobileMenuOpen" id="mobile-nav" class="container mobile-nav">
        <RouterLink v-for="link in links" :key="link.to" :to="link.to">{{ t(link.label) }}</RouterLink>
        <template v-if="auth.isAuthenticated">
          <RouterLink to="/dashboard">{{ t('nav.dashboard') }}</RouterLink>
          <RouterLink to="/account">{{ t('nav.account') }}</RouterLink>
          <RouterLink v-if="auth.isAdmin" to="/admin">{{ t('nav.admin') }}</RouterLink>
        </template>
        <div class="mobile-footer">
          <LanguageSelector />
          <RouterLink v-if="!auth.isAuthenticated" to="/auth" class="btn btn-primary btn-sm">{{ t('nav.signIn') }}</RouterLink>
          <button v-else class="btn btn-ghost btn-sm" type="button" @click="handleLogout">{{ t('nav.logout') }}</button>
        </div>
      </nav>
    </Transition>
  </header>
</template>

<style scoped>
.navbar {
  position: sticky;
  top: 0;
  z-index: 1000;
  background: rgba(0, 0, 0, 0.72);
  backdrop-filter: saturate(180%) blur(20px);
  -webkit-backdrop-filter: saturate(180%) blur(20px);
  border-bottom: 1px solid var(--color-border);
}

.navbar-content {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-lg);
  height: 64px;
}

.logo {
  display: flex;
  align-items: center;
  gap: var(--space-xs);
  font-size: var(--font-size-lg);
  font-weight: var(--font-weight-semibold);
  color: var(--color-text);
}

.logo:hover {
  color: var(--color-text);
}

.nav-links,
.nav-actions {
  display: none;
  align-items: center;
  gap: var(--space-lg);
}

.nav-actions {
  gap: var(--space-sm);
}

.nav-links a {
  font-size: var(--font-size-sm);
  font-weight: var(--font-weight-medium);
  color: var(--color-text-soft);
}

.nav-links a:hover,
.nav-links a.active {
  color: var(--color-text);
}

.mobile-nav {
  display: flex;
  flex-direction: column;
  gap: var(--space-2xs);
  padding-bottom: var(--space-lg);
}

.mobile-nav a:not(.btn) {
  padding: var(--space-sm);
  border-radius: var(--radius-md);
  color: var(--color-text-soft);
  font-weight: var(--font-weight-medium);
}

.mobile-nav a:not(.btn):hover,
.mobile-nav a.router-link-exact-active:not(.btn) {
  background: var(--color-surface);
  color: var(--color-text);
}

.mobile-footer {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding-top: var(--space-md);
  margin-top: var(--space-xs);
  border-top: 1px solid var(--color-border);
}

.slide-enter-active,
.slide-leave-active {
  transition: opacity var(--transition-base), transform var(--transition-base);
}

.slide-enter-from,
.slide-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

@media (min-width: 900px) {
  .nav-links,
  .nav-actions {
    display: flex;
  }

  .mobile-toggle,
  .mobile-nav {
    display: none;
  }
}
</style>

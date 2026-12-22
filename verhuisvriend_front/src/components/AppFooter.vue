<script setup lang="ts">
import { RouterLink } from 'vue-router'
import AppLogo from './AppLogo.vue'

const currentYear = new Date().getFullYear()
const repositoryUrl = 'https://github.com/thekogami/VerhuisVriend'
</script>

<template>
  <footer class="footer">
    <div class="container">
      <div class="footer-content">
        <div class="footer-brand">
          <div class="logo">
            <AppLogo :size="28" />
            <span>VerhuisVriend</span>
          </div>
          <p>{{ $t('footer.tagline') }}</p>
        </div>

        <div class="footer-links">
          <div>
            <h2>{{ $t('footer.product') }}</h2>
            <RouterLink to="/neighborhoods">{{ $t('footer.neighborhoods') }}</RouterLink>
            <RouterLink to="/companies">{{ $t('footer.companies') }}</RouterLink>
            <RouterLink to="/plan">{{ $t('footer.planMove') }}</RouterLink>
          </div>
          <div>
            <h2>{{ $t('footer.legal') }}</h2>
            <RouterLink to="/legal/privacy">{{ $t('footer.privacy') }}</RouterLink>
            <RouterLink to="/legal/terms">{{ $t('footer.terms') }}</RouterLink>
            <RouterLink to="/legal/reviews">{{ $t('footer.reviewPolicy') }}</RouterLink>
            <RouterLink to="/legal/imprint">{{ $t('footer.imprint') }}</RouterLink>
            <RouterLink to="/legal/attributions">{{ $t('footer.attributions') }}</RouterLink>
          </div>
          <div>
            <h2>{{ $t('footer.resources') }}</h2>
            <a :href="repositoryUrl" target="_blank" rel="noopener noreferrer">{{ $t('footer.github') }}</a>
            <a :href="`${repositoryUrl}/blob/main/docs/API.md`" target="_blank" rel="noopener noreferrer">{{ $t('footer.apiDocs') }}</a>
          </div>
        </div>
      </div>

      <p class="footer-bottom">
        &copy; {{ currentYear }} VerhuisVriend · {{ $t('footer.copyright') }}<br />
        {{ $t('footer.dataAttribution') }}
      </p>
    </div>
  </footer>
</template>

<style scoped>
.footer {
  background: var(--color-background-soft);
  border-top: 1px solid var(--color-border);
  padding: var(--space-2xl) 0 var(--space-lg);
}

.footer-content {
  display: grid;
  gap: var(--space-xl);
  margin-bottom: var(--space-xl);
}

.logo {
  display: flex;
  align-items: center;
  gap: var(--space-xs);
  font-weight: var(--font-weight-semibold);
  margin-bottom: var(--space-xs);
}

.footer-brand p {
  font-size: var(--font-size-sm);
  max-width: 320px;
}

.footer-links {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
  gap: var(--space-lg);
}

.footer-links h2 {
  font-size: var(--font-size-xs);
  text-transform: uppercase;
  letter-spacing: 0.06em;
  color: var(--color-text-mute);
  margin-bottom: var(--space-xs);
}

.footer-links a {
  display: block;
  padding: var(--space-2xs) 0;
  font-size: var(--font-size-sm);
  color: var(--color-text-soft);
}

.footer-links a:hover {
  color: var(--color-text);
}

.footer-bottom {
  padding-top: var(--space-lg);
  border-top: 1px solid var(--color-border);
  text-align: center;
  font-size: var(--font-size-xs);
  color: var(--color-text-mute);
}

@media (min-width: 768px) {
  .footer-content {
    grid-template-columns: 2fr 3fr;
  }
}
</style>

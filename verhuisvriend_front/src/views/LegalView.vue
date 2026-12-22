<script setup lang="ts">
import { computed, watchEffect } from 'vue'
import { RouterLink } from 'vue-router'
import { LEGAL_DOCUMENTS, type LegalDocumentId } from '@/legal/documents'
import { operatorIsConfigured } from '@/legal/operator'
import { useFormat } from '@/composables/useFormat'

const props = defineProps<{ doc: LegalDocumentId }>()
const { date } = useFormat()

const document_ = computed(() => LEGAL_DOCUMENTS[props.doc])
const others: { id: LegalDocumentId; path: string }[] = [
  { id: 'privacy', path: '/legal/privacy' },
  { id: 'terms', path: '/legal/terms' },
  { id: 'reviews', path: '/legal/reviews' },
  { id: 'imprint', path: '/legal/imprint' },
  { id: 'attributions', path: '/legal/attributions' },
]

watchEffect(() => {
  document.title = `${document_.value.title} · VerhuisVriend`
})
</script>

<template>
  <div class="container container-narrow section legal">
    <p v-if="!operatorIsConfigured" class="alert alert-warning" role="note">{{ $t('legal.draftNotice') }}</p>
    <p class="alert alert-info text-small">{{ $t('legal.englishOnly') }}</p>

    <article>
      <h1>{{ document_.title }}</h1>
      <p class="text-muted text-small">{{ $t('legal.lastUpdated', { date: date(`${document_.updated}T12:00:00Z`, 'long') }) }}</p>
      <p v-if="document_.intro" class="lead">{{ document_.intro }}</p>

      <section v-for="section in document_.sections" :key="section.heading">
        <h2>{{ section.heading }}</h2>
        <p v-for="(paragraph, i) in section.paragraphs ?? []" :key="`p${i}`">{{ paragraph }}</p>
        <ul v-if="section.items?.length">
          <li v-for="(item, i) in section.items" :key="`i${i}`">{{ item }}</li>
        </ul>
        <ul v-if="section.links?.length" class="links">
          <li v-for="link in section.links" :key="link.href">
            <a :href="link.href" target="_blank" rel="noopener noreferrer">{{ link.label }} ↗</a>
          </li>
        </ul>
      </section>
    </article>

    <nav class="other-docs" :aria-label="$t('footer.legal')">
      <RouterLink v-for="other in others.filter((o) => o.id !== doc)" :key="other.id" :to="other.path">
        {{ LEGAL_DOCUMENTS[other.id].title }}
      </RouterLink>
    </nav>
  </div>
</template>

<style scoped>
.legal h1 {
  margin-bottom: var(--space-2xs);
}

.legal h2 {
  font-size: var(--font-size-xl);
  margin: var(--space-xl) 0 var(--space-xs);
}

.legal p,
.legal li {
  line-height: 1.7;
}

.legal p + p {
  margin-top: var(--space-xs);
}

.legal ul {
  padding-left: var(--space-lg);
  display: grid;
  gap: var(--space-2xs);
}

.lead {
  font-size: var(--font-size-lg);
  margin-top: var(--space-md);
}

.links {
  margin-top: var(--space-xs);
}

.other-docs {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-md);
  margin-top: var(--space-2xl);
  padding-top: var(--space-lg);
  border-top: 1px solid var(--color-border);
  font-size: var(--font-size-sm);
}
</style>

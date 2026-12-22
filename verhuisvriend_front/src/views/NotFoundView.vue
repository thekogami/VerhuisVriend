<template>
  <div class="container section text-center not-found">
    <p class="code" aria-hidden="true">404</p>
    <h1>{{ $t('notFound.title') }}</h1>
    <p>{{ $t('notFound.text') }}</p>
    <RouterLink to="/" class="btn btn-primary">{{ $t('notFound.home') }}</RouterLink>
  </div>
</template>

<style scoped>
.not-found {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-md);
  min-height: 60vh;
  justify-content: center;
}

.code {
  font-size: 6rem;
  font-weight: var(--font-weight-bold);
  line-height: 1;
  color: var(--color-primary);
}
</style>

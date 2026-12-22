<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { moveApi, type Move, type MoveInput } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import AsyncState from '@/components/AsyncState.vue'
import BaseModal from '@/components/BaseModal.vue'
import MoveForm from '@/components/MoveForm.vue'
import MoveSummaryCard from '@/components/MoveSummaryCard.vue'

const auth = useAuthStore()
const toast = useToastStore()
const route = useRoute()
const router = useRouter()
const { t } = useI18n()

const moves = ref<Move[]>([])
const loading = ref(false)
const error = ref<string | null>(null)
const creating = ref(false)
const submitting = ref(false)
// Arriving from a neighborhood page pre-selects it in the form.
const presetNeighborhood = typeof route.query.neighborhood === 'string' ? route.query.neighborhood : undefined

async function load() {
  loading.value = true
  error.value = null
  try {
    moves.value = await moveApi.list()
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
}

async function createMove(input: MoveInput) {
  submitting.value = true
  try {
    const detail = await moveApi.create(input)
    toast.success(t('plan.form.created'))
    creating.value = false
    router.push(`/moves/${detail.move.id}`)
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}

onMounted(() => {
  if (auth.isAuthenticated) {
    void load()
    if (presetNeighborhood) creating.value = true
  }
})

const features = ['checklist', 'deadlines', 'progress', 'notes']
</script>

<template>
  <div>
    <section class="page-header">
      <div class="container">
        <h1>{{ $t('plan.title') }}</h1>
        <p>{{ $t('plan.subtitle') }}</p>
      </div>
    </section>

    <section class="section">
      <div v-if="!auth.isAuthenticated" class="container container-narrow guest card">
        <h2>{{ $t('plan.guestTitle') }}</h2>
        <p>{{ $t('plan.guestText') }}</p>
        <ul class="features">
          <li v-for="f in features" :key="f"><span class="check" aria-hidden="true">✓</span>{{ $t(`plan.features.${f}`) }}</li>
        </ul>
        <RouterLink :to="{ name: 'auth', query: { redirect: route.fullPath } }" class="btn btn-primary btn-lg">{{ $t('plan.guestCta') }}</RouterLink>
      </div>

      <div v-else class="container stack">
        <div class="row">
          <h2>{{ $t('plan.myMoves') }}</h2>
          <span class="spacer" />
          <button type="button" class="btn btn-primary" @click="creating = true">+ {{ $t('plan.newMove') }}</button>
        </div>

        <AsyncState :loading="loading" :error="error" :empty="!moves.length" :empty-text="$t('plan.noMoves')" @retry="load">
          <template #empty>
            <button type="button" class="btn btn-primary" @click="creating = true">{{ $t('plan.newMove') }}</button>
          </template>
          <div class="grid grid-2">
            <MoveSummaryCard v-for="move in moves" :key="move.id" :move="move" />
          </div>
        </AsyncState>
      </div>
    </section>

    <BaseModal :open="creating" :title="$t('plan.newMove')" @close="creating = false">
      <MoveForm v-if="creating" :submitting="submitting" :preset-neighborhood-id="presetNeighborhood" @submit="createMove" @cancel="creating = false" />
    </BaseModal>
  </div>
</template>

<style scoped>
.guest {
  text-align: center;
  padding: var(--space-2xl);
}

.guest p {
  margin: var(--space-sm) 0 var(--space-lg);
}

.features {
  list-style: none;
  display: grid;
  gap: var(--space-sm);
  max-width: 420px;
  margin: 0 auto var(--space-xl);
  text-align: left;
}

.features li {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
}

.check {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  flex-shrink: 0;
  border-radius: 50%;
  background: var(--color-primary-soft);
  color: var(--color-primary-hover);
  font-weight: var(--font-weight-bold);
}
</style>

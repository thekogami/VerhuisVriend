<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { companyApi, type Company, type CompanyInput } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { useToastStore } from '@/stores/toast'
import AsyncState from '@/components/AsyncState.vue'
import CompanyForm from '@/components/CompanyForm.vue'

/** `/companies/new` (suggest a company) and `/companies/:id/edit` (verified owner or admin). */
const props = defineProps<{ id?: string }>()
const router = useRouter()
const toast = useToastStore()
const { t } = useI18n()

const company = ref<Company | null>(null)
const loading = ref(Boolean(props.id))
const error = ref<string | null>(null)
const submitting = ref(false)

onMounted(async () => {
  if (!props.id) return
  try {
    company.value = await companyApi.get(props.id)
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
})

async function save(input: CompanyInput) {
  submitting.value = true
  try {
    if (props.id) {
      const updated = await companyApi.update(props.id, input)
      toast.success(t('companyDetail.listingSaved'))
      router.push(`/companies/${updated.id}`)
    } else {
      const created = await companyApi.submit(input)
      toast.success(created.status === 'approved' ? t('companyDetail.listingSaved') : t('companyForm.submitted'))
      router.push(`/companies/${created.id}`)
    }
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <div class="container container-narrow section stack">
    <header>
      <h1>{{ id ? $t('companyDetail.editListing') : $t('companyForm.suggestTitle') }}</h1>
      <p v-if="!id" class="text-muted">{{ $t('companyForm.suggestText') }}</p>
    </header>
    <AsyncState :loading="loading" :error="error">
      <div class="card">
        <CompanyForm
          :key="company?.id ?? 'new'"
          :initial="company"
          :submitting="submitting"
          :submit-label="id ? $t('common.save') : $t('companyForm.submit')"
          @submit="save"
          @cancel="router.back()"
        />
      </div>
    </AsyncState>
  </div>
</template>

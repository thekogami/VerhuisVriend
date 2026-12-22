<script setup lang="ts">
import { reactive } from 'vue'
import type { Company, CompanyInput } from '@/services/api'

const props = defineProps<{ initial?: Company | null; submitting?: boolean; submitLabel: string }>()
const emit = defineEmits<{ submit: [input: CompanyInput]; cancel: [] }>()

const list = (values?: string[]) => (values ?? []).join(', ')
const form = reactive({
  name: props.initial?.name ?? '',
  description: props.initial?.description ?? '',
  email: props.initial?.email ?? '',
  phone: props.initial?.phone ?? '',
  website: props.initial?.website ?? '',
  address: props.initial?.address ?? '',
  postcode: props.initial?.postcode ?? '',
  city: props.initial?.city ?? '',
  kvkNumber: props.initial?.kvkNumber ?? '',
  serviceAreas: list(props.initial?.serviceAreas),
  servicesOffered: list(props.initial?.servicesOffered),
  languagesSpoken: list(props.initial?.languagesSpoken),
  startingPrice: props.initial?.startingPrice ?? (null as number | null),
})

const split = (value: string) =>
  value
    .split(',')
    .map((v) => v.trim())
    .filter(Boolean)
const orNull = (value: string) => value.trim() || null

function submit() {
  emit('submit', {
    name: form.name.trim(),
    description: orNull(form.description),
    email: orNull(form.email),
    phone: orNull(form.phone),
    website: orNull(form.website),
    address: orNull(form.address),
    postcode: orNull(form.postcode),
    city: orNull(form.city),
    kvkNumber: orNull(form.kvkNumber),
    serviceAreas: split(form.serviceAreas),
    servicesOffered: split(form.servicesOffered),
    languagesSpoken: split(form.languagesSpoken),
    startingPrice: typeof form.startingPrice === 'number' && Number.isFinite(form.startingPrice) ? form.startingPrice : null,
  })
}
</script>

<template>
  <form class="form" @submit.prevent="submit">
    <div class="field">
      <label for="co-name">{{ $t('companyForm.name') }}</label>
      <input id="co-name" v-model="form.name" class="input" required maxlength="120" autocomplete="organization" />
    </div>
    <div class="field">
      <label for="co-description">{{ $t('companyForm.description') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
      <textarea id="co-description" v-model="form.description" class="input" rows="3" maxlength="2000" />
    </div>

    <div class="form-row">
      <div class="field">
        <label for="co-website">{{ $t('companyForm.website') }}</label>
        <input id="co-website" v-model="form.website" class="input" type="url" maxlength="255" placeholder="https://" />
      </div>
      <div class="field">
        <label for="co-kvk">{{ $t('companyForm.kvkNumber') }}</label>
        <input id="co-kvk" v-model="form.kvkNumber" class="input" inputmode="numeric" maxlength="12" pattern="[0-9 .]{8,12}" placeholder="12345678" />
      </div>
    </div>

    <div class="form-row">
      <div class="field">
        <label for="co-email">{{ $t('companyForm.email') }}</label>
        <input id="co-email" v-model="form.email" class="input" type="email" maxlength="254" />
      </div>
      <div class="field">
        <label for="co-phone">{{ $t('companyForm.phone') }}</label>
        <input id="co-phone" v-model="form.phone" class="input" type="tel" maxlength="32" />
      </div>
    </div>

    <div class="form-row">
      <div class="field">
        <label for="co-address">{{ $t('companyForm.address') }}</label>
        <input id="co-address" v-model="form.address" class="input" maxlength="255" autocomplete="street-address" />
      </div>
      <div class="field">
        <label for="co-postcode">{{ $t('companyForm.postcode') }}</label>
        <input id="co-postcode" v-model="form.postcode" class="input" maxlength="10" autocomplete="postal-code" placeholder="1234 AB" />
      </div>
      <div class="field">
        <label for="co-city">{{ $t('companyForm.city') }}</label>
        <input id="co-city" v-model="form.city" class="input" maxlength="100" autocomplete="address-level2" />
      </div>
    </div>

    <div class="field">
      <label for="co-areas">{{ $t('companyForm.serviceAreas') }}</label>
      <input id="co-areas" v-model="form.serviceAreas" class="input" maxlength="1500" placeholder="Utrecht, Amersfoort" />
    </div>
    <div class="field">
      <label for="co-services">{{ $t('companyForm.services') }}</label>
      <input id="co-services" v-model="form.servicesOffered" class="input" maxlength="1500" />
    </div>
    <div class="form-row">
      <div class="field">
        <label for="co-languages">{{ $t('companyForm.languages') }}</label>
        <input id="co-languages" v-model="form.languagesSpoken" class="input" maxlength="500" placeholder="Dutch, English" />
      </div>
      <div class="field">
        <label for="co-price">{{ $t('companyForm.startingPrice') }}</label>
        <input id="co-price" v-model.number="form.startingPrice" class="input" type="number" min="0" step="1" />
      </div>
    </div>
    <p class="hint">{{ $t('companyForm.listHint') }}</p>

    <div class="row">
      <span class="spacer" />
      <button type="button" class="btn btn-ghost" @click="emit('cancel')">{{ $t('common.cancel') }}</button>
      <button type="submit" class="btn btn-primary" :disabled="submitting || !form.name.trim()">
        {{ submitting ? $t('common.saving') : submitLabel }}
      </button>
    </div>
  </form>
</template>

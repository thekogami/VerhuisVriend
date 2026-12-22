<script setup lang="ts">
import type { Company } from '@/services/api'

defineProps<{ company: Company }>()
</script>

<template>
  <div class="tag-list">
    <span v-if="company.isVerified" class="badge badge-success" :title="$t('companies.verifiedHint')">✔ {{ $t('companies.verified') }}</span>
    <span v-else class="badge" :title="$t('companies.unverifiedHint')">{{ $t('companies.unverified') }}</span>
    <span v-if="company.status === 'pending'" class="badge badge-warning">{{ $t('companies.statusPending') }}</span>
    <span v-if="company.status === 'rejected'" class="badge badge-error">{{ $t('companies.statusRejected') }}</span>
    <span v-if="company.isMine" class="badge badge-primary">{{ $t('companies.managedByYou') }}</span>
  </div>
</template>

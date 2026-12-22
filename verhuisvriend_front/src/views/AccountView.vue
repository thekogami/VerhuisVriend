<script setup lang="ts">
import { onMounted, reactive, ref } from 'vue'
import { RouterLink, useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { accountApi, companyApi, type Company } from '@/services/api'
import { getErrorMessage } from '@/services/http'
import { setLocale, SUPPORTED_LOCALES } from '@/i18n'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import { useFormat } from '@/composables/useFormat'
import CompanyBadges from '@/components/CompanyBadges.vue'

const auth = useAuthStore()
const toast = useToastStore()
const router = useRouter()
const { t, locale } = useI18n()
const { date } = useFormat()

const languageNames: Record<string, string> = { en: 'English', nl: 'Nederlands', pt: 'Português', es: 'Español', de: 'Deutsch', fr: 'Français' }

const profile = reactive({
  name: auth.user?.name ?? '',
  phone: auth.user?.phone ?? '',
  preferredLocale: auth.user?.preferredLocale ?? locale.value,
})
const passwords = reactive({ currentPassword: '', newPassword: '' })
const deletePassword = ref('')
const busy = ref<'profile' | 'password' | 'sessions' | 'export' | 'delete' | null>(null)
const myCompanies = ref<Company[]>([])

onMounted(async () => {
  try {
    myCompanies.value = await companyApi.mine()
  } catch {
    /* optional section */
  }
})

/** GDPR Art. 15/20: download everything we store about the user as a JSON file. */
async function exportData() {
  busy.value = 'export'
  try {
    const blob = await accountApi.exportData()
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `verhuisvriend-export-${new Date().toISOString().slice(0, 10)}.json`
    document.body.appendChild(link)
    link.click()
    link.remove()
    URL.revokeObjectURL(url)
    toast.success(t('account.exported'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    busy.value = null
  }
}

async function saveProfile() {
  busy.value = 'profile'
  try {
    auth.setUser(await accountApi.update({ name: profile.name.trim(), phone: profile.phone.trim(), preferredLocale: profile.preferredLocale }))
    setLocale(profile.preferredLocale)
    toast.success(t('account.profileSaved'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    busy.value = null
  }
}

async function changePassword() {
  busy.value = 'password'
  try {
    await accountApi.changePassword({ ...passwords })
    passwords.currentPassword = ''
    passwords.newPassword = ''
    toast.success(t('account.passwordChanged'))
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    busy.value = null
  }
}

async function logoutEverywhere() {
  busy.value = 'sessions'
  await auth.logout(true)
  busy.value = null
  toast.info(t('auth.signedOut'))
  router.push('/')
}

async function deleteAccount() {
  if (!confirm(t('common.confirmDelete'))) return
  busy.value = 'delete'
  try {
    await accountApi.deleteAccount(deletePassword.value)
    auth.clearSession()
    toast.success(t('account.accountDeleted'))
    router.push('/')
  } catch (err) {
    toast.error(getErrorMessage(err))
  } finally {
    busy.value = null
    deletePassword.value = ''
  }
}
</script>

<template>
  <div class="container container-narrow section stack">
    <header>
      <h1>{{ $t('account.title') }}</h1>
      <p v-if="auth.user" class="text-muted">
        {{ auth.user.email }}<template v-if="auth.user.createdAt"> · {{ $t('account.memberSince', { date: date(auth.user.createdAt) }) }}</template>
      </p>
    </header>

    <form class="card form" @submit.prevent="saveProfile">
      <h2 class="panel-title">{{ $t('account.profile') }}</h2>
      <div class="form-row">
        <div class="field">
          <label for="acc-name">{{ $t('auth.name') }}</label>
          <input id="acc-name" v-model="profile.name" class="input" required maxlength="100" autocomplete="name" />
        </div>
        <div class="field">
          <label for="acc-phone">{{ $t('auth.phone') }}</label>
          <input id="acc-phone" v-model="profile.phone" class="input" type="tel" maxlength="32" autocomplete="tel" />
        </div>
      </div>
      <div class="field">
        <label for="acc-locale">{{ $t('account.preferredLanguage') }}</label>
        <select id="acc-locale" v-model="profile.preferredLocale" class="input">
          <option v-for="code in SUPPORTED_LOCALES" :key="code" :value="code">{{ languageNames[code] }}</option>
        </select>
      </div>
      <div class="row">
        <span class="spacer" />
        <button type="submit" class="btn btn-primary" :disabled="busy === 'profile'">{{ busy === 'profile' ? $t('common.saving') : $t('common.save') }}</button>
      </div>
    </form>

    <form class="card form" @submit.prevent="changePassword">
      <h2 class="panel-title">{{ $t('account.security') }}</h2>
      <!-- Hidden username helps password managers associate the new password with the account. -->
      <input type="email" class="sr-only" autocomplete="username" :value="auth.user?.email" tabindex="-1" aria-hidden="true" readonly />
      <div class="form-row">
        <div class="field">
          <label for="acc-current">{{ $t('account.currentPassword') }}</label>
          <input id="acc-current" v-model="passwords.currentPassword" class="input" type="password" required autocomplete="current-password" maxlength="72" />
        </div>
        <div class="field">
          <label for="acc-new">{{ $t('account.newPassword') }}</label>
          <input id="acc-new" v-model="passwords.newPassword" class="input" type="password" required minlength="8" maxlength="72" autocomplete="new-password" aria-describedby="acc-new-hint" />
          <span id="acc-new-hint" class="hint">{{ $t('auth.passwordHint') }}</span>
        </div>
      </div>
      <div class="row">
        <span class="spacer" />
        <button type="submit" class="btn btn-primary" :disabled="busy === 'password'">{{ $t('account.changePassword') }}</button>
      </div>
    </form>

    <section class="card stack">
      <h2 class="panel-title">{{ $t('account.sessions') }}</h2>
      <p>{{ $t('account.sessionsText') }}</p>
      <div>
        <button type="button" class="btn btn-secondary" :disabled="busy === 'sessions'" @click="logoutEverywhere">{{ $t('account.logoutAll') }}</button>
      </div>
    </section>

    <section v-if="myCompanies.length" class="card stack">
      <h2 class="panel-title">{{ $t('account.myCompanies') }}</h2>
      <RouterLink v-for="c in myCompanies" :key="c.id" :to="`/companies/${c.id}`" class="company-row">
        <strong>{{ c.name }}</strong>
        <CompanyBadges :company="c" />
      </RouterLink>
    </section>

    <section class="card stack">
      <h2 class="panel-title">{{ $t('account.dataTitle') }}</h2>
      <p>{{ $t('account.dataText') }}</p>
      <div>
        <button type="button" class="btn btn-secondary" :disabled="busy === 'export'" @click="exportData">{{ $t('account.exportButton') }}</button>
      </div>
      <p class="text-small text-muted">
        <RouterLink to="/legal/privacy">{{ $t('footer.privacy') }}</RouterLink>
      </p>
    </section>

    <form class="card form danger" @submit.prevent="deleteAccount">
      <h2 class="panel-title">{{ $t('account.dangerZone') }}</h2>
      <p>{{ $t('account.deleteText') }}</p>
      <div class="field">
        <label for="acc-delete">{{ $t('account.deleteConfirmLabel') }}</label>
        <input id="acc-delete" v-model="deletePassword" class="input" type="password" required autocomplete="current-password" maxlength="72" />
      </div>
      <div>
        <button type="submit" class="btn btn-danger" :disabled="!deletePassword || busy === 'delete'">{{ $t('account.deleteAccount') }}</button>
      </div>
    </form>
  </div>
</template>

<style scoped>
.company-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-sm);
  color: var(--color-text);
}

.danger {
  border-color: rgba(255, 69, 58, 0.4);
}
</style>

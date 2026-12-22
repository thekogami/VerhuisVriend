<script setup lang="ts">
import { computed, reactive, ref } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { useAuthStore } from '@/stores/auth'
import { useToastStore } from '@/stores/toast'
import { getErrorMessage } from '@/services/http'
import { safeRedirect } from '@/utils/redirect'
import { setLocale } from '@/i18n'
import AppLogo from '@/components/AppLogo.vue'

const auth = useAuthStore()
const toast = useToastStore()
const route = useRoute()
const router = useRouter()
const { t, locale } = useI18n()

const isLogin = ref(route.query.mode !== 'register')
const loading = ref(false)
const error = ref('')
const showPassword = ref(false)
const form = reactive({ name: '', email: '', password: '', phone: '', acceptTerms: false })

/** Mirrors the server policy so users get instant feedback (the server remains authoritative). */
const passwordValid = computed(
  () => form.password.length >= 8 && new TextEncoder().encode(form.password).length <= 72 && /\p{L}/u.test(form.password) && /\p{N}/u.test(form.password),
)

function toggleMode() {
  isLogin.value = !isLogin.value
  error.value = ''
}

async function handleSubmit() {
  error.value = ''
  if (!isLogin.value && !passwordValid.value) {
    error.value = t('auth.passwordHint')
    return
  }
  if (!isLogin.value && !form.acceptTerms) {
    error.value = t('auth.mustAcceptTerms')
    return
  }
  loading.value = true
  try {
    if (isLogin.value) {
      await auth.login(form.email.trim(), form.password)
      if (auth.user?.preferredLocale) setLocale(auth.user.preferredLocale)
      toast.success(t('auth.signedIn', { name: auth.user?.name ?? '' }))
    } else {
      await auth.register({
        name: form.name.trim(),
        email: form.email.trim(),
        password: form.password,
        phone: form.phone.trim() || undefined,
        preferredLocale: locale.value,
        acceptTerms: form.acceptTerms,
      })
      toast.success(t('auth.registered', { name: auth.user?.name ?? '' }))
    }
    form.password = ''
    router.replace(safeRedirect(route.query.redirect))
  } catch (err) {
    error.value = getErrorMessage(err)
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="auth-page">
    <div class="auth-card">
      <header class="auth-header">
        <AppLogo :size="44" />
        <h1>{{ isLogin ? $t('auth.welcomeBack') : $t('auth.createAccount') }}</h1>
        <p>{{ isLogin ? $t('auth.signInSubtitle') : $t('auth.registerSubtitle') }}</p>
      </header>

      <form class="form" novalidate @submit.prevent="handleSubmit">
        <div v-if="error" class="alert alert-error" role="alert">{{ error }}</div>

        <div v-if="!isLogin" class="field">
          <label for="name">{{ $t('auth.name') }}</label>
          <input id="name" v-model="form.name" class="input" type="text" autocomplete="name" required maxlength="100" />
        </div>

        <div class="field">
          <label for="email">{{ $t('auth.email') }}</label>
          <input id="email" v-model="form.email" class="input" type="email" autocomplete="email" required maxlength="254" />
        </div>

        <div class="field">
          <label for="password">{{ $t('auth.password') }}</label>
          <div class="password">
            <input
              id="password"
              v-model="form.password"
              class="input"
              :type="showPassword ? 'text' : 'password'"
              :autocomplete="isLogin ? 'current-password' : 'new-password'"
              required
              maxlength="72"
              :aria-describedby="isLogin ? undefined : 'password-hint'"
            />
            <button type="button" class="icon-btn toggle" :aria-label="showPassword ? $t('auth.hidePassword') : $t('auth.showPassword')" @click="showPassword = !showPassword">
              {{ showPassword ? '🙈' : '👁️' }}
            </button>
          </div>
          <span v-if="!isLogin" id="password-hint" class="hint" :class="{ ok: passwordValid }">{{ $t('auth.passwordHint') }}</span>
        </div>

        <div v-if="!isLogin" class="field">
          <label for="phone">{{ $t('auth.phone') }} <span class="text-muted">({{ $t('common.optional') }})</span></label>
          <input id="phone" v-model="form.phone" class="input" type="tel" autocomplete="tel" maxlength="32" placeholder="+31 6 12345678" />
        </div>

        <label v-if="!isLogin" class="checkbox terms">
          <input v-model="form.acceptTerms" type="checkbox" required />
          <i18n-t keypath="auth.acceptTerms" tag="span" scope="global">
            <template #terms>
              <RouterLink to="/legal/terms" target="_blank">{{ $t('auth.termsLink') }}</RouterLink>
            </template>
            <template #privacy>
              <RouterLink to="/legal/privacy" target="_blank">{{ $t('auth.privacyLink') }}</RouterLink>
            </template>
          </i18n-t>
        </label>

        <button type="submit" class="btn btn-primary btn-lg btn-block" :disabled="loading || (!isLogin && !form.acceptTerms)">
          <span v-if="loading" class="spinner spinner-sm" aria-hidden="true" />
          {{ isLogin ? $t('auth.signIn') : $t('auth.signUp') }}
        </button>
      </form>

      <p class="auth-footer">
        {{ isLogin ? $t('auth.noAccount') : $t('auth.haveAccount') }}
        <button type="button" class="link" @click="toggleMode">{{ isLogin ? $t('auth.switchToRegister') : $t('auth.switchToLogin') }}</button>
      </p>
    </div>
  </div>
</template>

<style scoped>
.auth-page {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: calc(100vh - 64px);
  padding: var(--space-xl) var(--space-md);
  background: radial-gradient(ellipse at top, rgba(10, 132, 255, 0.15), transparent 60%);
}

.auth-card {
  width: 100%;
  max-width: 440px;
  background: var(--color-surface);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-2xl);
  padding: var(--space-xl);
  box-shadow: 0 20px 60px var(--color-shadow);
}

.auth-header {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-xs);
  text-align: center;
  margin-bottom: var(--space-lg);
}

.auth-header h1 {
  font-size: var(--font-size-3xl);
}

.password {
  position: relative;
}

.password .input {
  padding-right: 3rem;
}

.toggle {
  position: absolute;
  right: 4px;
  top: 50%;
  transform: translateY(-50%);
}

.terms {
  align-items: flex-start;
  font-size: var(--font-size-sm);
  line-height: 1.5;
}

.hint.ok {
  color: var(--color-success);
}

.auth-footer {
  margin-top: var(--space-lg);
  text-align: center;
  font-size: var(--font-size-sm);
}

.link {
  background: none;
  border: none;
  color: var(--color-primary);
  font-weight: var(--font-weight-medium);
  cursor: pointer;
}

.link:hover {
  text-decoration: underline;
}
</style>

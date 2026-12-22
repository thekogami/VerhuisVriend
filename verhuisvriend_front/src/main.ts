import './assets/main.css'

import { createApp } from 'vue'
import { createPinia } from 'pinia'

import App from './App.vue'
import router from './router'
import i18n from './i18n'
import { installAuthInterceptor, useAuthStore } from './stores/auth'
import { useToastStore } from './stores/toast'

const app = createApp(App)

app.use(createPinia())
app.use(i18n)
app.use(router)

// When the API rejects our token (expired, revoked, account deactivated) sign out and go to login.
installAuthInterceptor(() => {
  useToastStore().info(i18n.global.t('errors.sessionExpired'))
  const current = router.currentRoute.value
  if (current.meta.requiresAuth) {
    router.push({ name: 'auth', query: { redirect: current.fullPath } })
  }
})

// Validate a stored session in the background; the UI renders immediately.
void useAuthStore().refreshUser()

app.mount('#app')

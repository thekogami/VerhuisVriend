import { createRouter, createWebHistory, type RouteLocationNormalized } from 'vue-router'
import HomeView from '@/views/HomeView.vue'
import { useAuthStore } from '@/stores/auth'
import i18n from '@/i18n'
import { safeRedirect } from '@/utils/redirect'

declare module 'vue-router' {
  interface RouteMeta {
    requiresAuth?: boolean
    requiresAdmin?: boolean
    guestOnly?: boolean
    /** i18n key for the document title. */
    title?: string
  }
}

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    { path: '/', name: 'home', component: HomeView, meta: { title: 'nav.home' } },
    {
      path: '/neighborhoods',
      name: 'neighborhoods',
      component: () => import('@/views/NeighborhoodsView.vue'),
      meta: { title: 'nav.neighborhoods' },
    },
    {
      path: '/neighborhoods/:id',
      name: 'neighborhood-detail',
      component: () => import('@/views/NeighborhoodDetailView.vue'),
      props: true,
      meta: { title: 'nav.neighborhoods' },
    },
    {
      path: '/companies',
      name: 'companies',
      component: () => import('@/views/CompaniesView.vue'),
      meta: { title: 'nav.companies' },
    },
    {
      path: '/companies/new',
      name: 'company-new',
      component: () => import('@/views/CompanyFormView.vue'),
      meta: { requiresAuth: true, title: 'companyForm.suggestTitle' },
    },
    {
      path: '/companies/:id/edit',
      name: 'company-edit',
      component: () => import('@/views/CompanyFormView.vue'),
      props: true,
      meta: { requiresAuth: true, title: 'companyDetail.editListing' },
    },
    {
      path: '/companies/:id',
      name: 'company-detail',
      component: () => import('@/views/CompanyDetailView.vue'),
      props: true,
      meta: { title: 'nav.companies' },
    },
    { path: '/plan', name: 'plan', component: () => import('@/views/PlanView.vue'), meta: { title: 'nav.planMove' } },
    {
      path: '/moves/:id',
      name: 'move-detail',
      component: () => import('@/views/MoveDetailView.vue'),
      props: true,
      meta: { requiresAuth: true, title: 'nav.planMove' },
    },
    {
      path: '/auth',
      name: 'auth',
      component: () => import('@/views/AuthView.vue'),
      meta: { guestOnly: true, title: 'nav.signIn' },
    },
    {
      path: '/dashboard',
      name: 'dashboard',
      component: () => import('@/views/DashboardView.vue'),
      meta: { requiresAuth: true, title: 'nav.dashboard' },
    },
    {
      path: '/account',
      name: 'account',
      component: () => import('@/views/AccountView.vue'),
      meta: { requiresAuth: true, title: 'nav.account' },
    },
    {
      path: '/admin',
      name: 'admin',
      component: () => import('@/views/AdminView.vue'),
      meta: { requiresAuth: true, requiresAdmin: true, title: 'admin.title' },
    },
    {
      path: '/legal/:doc(privacy|terms|reviews|imprint|attributions)',
      name: 'legal',
      component: () => import('@/views/LegalView.vue'),
      props: true,
      meta: { title: 'footer.legal' },
    },
    {
      path: '/:pathMatch(.*)*',
      name: 'not-found',
      component: () => import('@/views/NotFoundView.vue'),
      meta: { title: 'notFound.title' },
    },
  ],
  scrollBehavior(to, _from, savedPosition) {
    if (savedPosition) return savedPosition
    if (to.hash) return { el: to.hash, behavior: 'smooth' }
    return { top: 0 }
  },
})

router.beforeEach((to: RouteLocationNormalized) => {
  const auth = useAuthStore()
  if (to.meta.requiresAuth && !auth.isAuthenticated) {
    return { name: 'auth', query: { redirect: to.fullPath } }
  }
  // UX only: the API enforces the admin role on every moderation endpoint.
  if (to.meta.requiresAdmin && !auth.isAdmin) {
    return { name: 'not-found', params: { pathMatch: to.path.slice(1).split('/') } }
  }
  if (to.meta.guestOnly && auth.isAuthenticated) {
    return safeRedirect(to.query.redirect)
  }
  return true
})

router.afterEach((to) => {
  const title = to.meta.title ? i18n.global.t(to.meta.title) : ''
  document.title = title ? `${title} · VerhuisVriend` : 'VerhuisVriend'
})

export default router

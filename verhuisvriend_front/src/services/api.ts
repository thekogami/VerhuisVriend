import { http } from './http'

// ---------- Shared ----------

export interface Page<T> {
  items: T[]
  metadata: { page: number; per: number; total: number; pageCount: number }
}

// ---------- Users & auth ----------

export type Role = 'user' | 'admin'

export interface User {
  id: string
  name: string
  email: string
  role: Role
  phone?: string
  preferredLocale?: string
  createdAt?: string
}

export interface AuthResponse {
  user: User
  token: string
  expiresAt: string
}

export interface RegisterPayload {
  name: string
  email: string
  password: string
  phone?: string
  preferredLocale?: string
  acceptTerms: boolean
}

// ---------- Catalogue ----------

/** A Dutch district with official CBS statistics. Every statistic may be missing (suppressed by CBS). */
export interface Neighborhood {
  id: string
  code: string
  name: string
  municipality: string
  municipalityCode: string
  description?: string
  latitude: number
  longitude: number
  population?: number
  populationDensity?: number
  /** Average WOZ value in EUR. */
  averageHomeValue?: number
  rentalHomesPercentage?: number
  ownerOccupiedPercentage?: number
  singlePersonHouseholdsPercentage?: number
  age15To24Percentage?: number
  age25To44Percentage?: number
  trainStationKm?: number
  supermarketKm?: number
  generalPractitionerKm?: number
  primarySchoolKm?: number
  daycareKm?: number
  dataYear: number
  dataSource: string
  distanceKm?: number
  updatedAt?: string
}

export type NeighborhoodSort = 'name' | 'population' | 'homeValue' | 'station'

export interface NeighborhoodQuery {
  q?: string
  municipality?: string
  maxHomeValue?: number
  maxStationKm?: number
  sort?: NeighborhoodSort
  page?: number
  per?: number
}

export type CompanyStatus = 'pending' | 'approved' | 'rejected'
export type CompanySource = 'osm' | 'submission' | 'admin'

export interface Company {
  id: string
  name: string
  description?: string
  email?: string
  phone?: string
  website?: string
  address?: string
  postcode?: string
  city?: string
  latitude?: number
  longitude?: number
  kvkNumber?: string
  serviceAreas: string[]
  servicesOffered: string[]
  languagesSpoken: string[]
  startingPrice?: number
  status: CompanyStatus
  source: CompanySource
  isVerified: boolean
  isMine: boolean
  averageRating?: number
  reviewCount: number
  updatedAt?: string
}

export interface CompanyInput {
  name: string
  description?: string | null
  email?: string | null
  phone?: string | null
  website?: string | null
  address?: string | null
  postcode?: string | null
  city?: string | null
  kvkNumber?: string | null
  serviceAreas?: string[]
  servicesOffered?: string[]
  languagesSpoken?: string[]
  startingPrice?: number | null
}

export interface CompanyQuery {
  q?: string
  city?: string
  language?: string
  verified?: boolean
  sort?: 'rating' | 'price' | 'name'
  page?: number
  per?: number
}

export type ClaimStatus = 'pending' | 'approved' | 'rejected'

export interface CompanyClaim {
  id: string
  companyID: string
  companyName?: string
  kvkNumber: string
  jobTitle: string
  message?: string
  status: ClaimStatus
  claimantName?: string
  claimantEmail?: string
  createdAt?: string
  reviewedAt?: string
}

export interface Review {
  id: string
  rating: number
  comment?: string
  authorName: string
  isVerifiedMove: boolean
  isMine: boolean
  createdAt?: string
  updatedAt?: string
}

export const REPORT_REASONS = ['fake', 'offensive', 'spam', 'conflict_of_interest', 'personal_data', 'other'] as const
export type ReportReason = (typeof REPORT_REASONS)[number]
export type ReportStatus = 'open' | 'dismissed' | 'actioned'

export interface ReviewReport {
  id: string
  reviewID: string
  reason: ReportReason
  details?: string
  status: ReportStatus
  reviewRating?: number
  reviewComment?: string
  reviewIsHidden?: boolean
  companyID?: string
  createdAt?: string
  resolvedAt?: string
}

// ---------- Planner ----------

export type MoveStatus = 'planning' | 'in_progress' | 'completed' | 'cancelled'
export type TaskPriority = 'low' | 'medium' | 'high'
export type TaskCategory = 'administration' | 'housing' | 'packing' | 'utilities' | 'transport' | 'finance' | 'other'
export type NoteCategory = 'general' | 'task' | 'reminder' | 'checklist'

export const MOVE_STATUSES: MoveStatus[] = ['planning', 'in_progress', 'completed', 'cancelled']
export const TASK_PRIORITIES: TaskPriority[] = ['low', 'medium', 'high']
export const TASK_CATEGORIES: TaskCategory[] = ['administration', 'housing', 'packing', 'utilities', 'transport', 'finance', 'other']
export const NOTE_CATEGORIES: NoteCategory[] = ['general', 'task', 'reminder', 'checklist']

export interface Move {
  id: string
  title: string
  moveDate: string
  fromLocation: string
  toLocation: string
  status: MoveStatus
  budget?: number
  companyID?: string
  neighborhoodID?: string
  taskCount: number
  completedTaskCount: number
  progress: number
  createdAt?: string
  updatedAt?: string
}

export interface MoveInput {
  title: string
  moveDate: string
  fromLocation: string
  toLocation: string
  status?: MoveStatus
  budget?: number | null
  companyID?: string | null
  neighborhoodID?: string | null
  generateChecklist?: boolean
}

export interface MoveTask {
  id: string
  moveID: string
  title: string
  description?: string
  category: TaskCategory
  priority: TaskPriority
  dueDate?: string
  isCompleted: boolean
  completedAt?: string
}

export interface TaskInput {
  title: string
  description?: string | null
  category?: TaskCategory
  priority?: TaskPriority
  dueDate?: string | null
  isCompleted?: boolean
}

export interface MoveDetail {
  move: Move
  tasks: MoveTask[]
  company?: Company
  neighborhood?: Neighborhood
}

export interface Note {
  id: string
  moveID?: string
  title: string
  content: string
  category: NoteCategory
  isPinned: boolean
  createdAt?: string
  updatedAt?: string
}

export interface NoteInput {
  title: string
  content: string
  category?: NoteCategory
  isPinned?: boolean
  moveID?: string | null
}

export interface Dashboard {
  moveCount: number
  activeMoveCount: number
  taskCount: number
  completedTaskCount: number
  overdueTaskCount: number
  noteCount: number
  nextMove?: Move
  upcomingTasks: { task: MoveTask; moveTitle: string }[]
}

// ---------- Endpoints ----------

const id = (value: string) => encodeURIComponent(value)

export const authApi = {
  register: (data: RegisterPayload) => http.post<AuthResponse>('/auth/register', data).then((r) => r.data),
  login: (data: { email: string; password: string }) => http.post<AuthResponse>('/auth/login', data).then((r) => r.data),
  logout: () => http.post('/auth/logout'),
  logoutAll: () => http.post('/auth/logout-all'),
}

export const accountApi = {
  me: () => http.get<User>('/users/me').then((r) => r.data),
  update: (data: { name?: string; phone?: string; preferredLocale?: string }) =>
    http.patch<User>('/users/me', data).then((r) => r.data),
  changePassword: (data: { currentPassword: string; newPassword: string }) => http.put('/users/me/password', data),
  deleteAccount: (password: string) => http.delete('/users/me', { data: { password } }),
  /** GDPR export: the raw JSON document, downloaded as a file by the caller. */
  exportData: () => http.get<Blob>('/users/me/export', { responseType: 'blob' }).then((r) => r.data),
}

export const neighborhoodApi = {
  list: (params: NeighborhoodQuery = {}) => http.get<Page<Neighborhood>>('/neighborhoods', { params }).then((r) => r.data),
  municipalities: () => http.get<string[]>('/neighborhoods/municipalities').then((r) => r.data),
  nearby: (lat: number, lon: number, radius = 3, excludeID?: string) =>
    http.get<Neighborhood[]>('/neighborhoods/nearby', { params: { lat, lon, radius, excludeID } }).then((r) => r.data),
  get: (neighborhoodID: string) => http.get<Neighborhood>(`/neighborhoods/${id(neighborhoodID)}`).then((r) => r.data),
}

export const companyApi = {
  list: (params: CompanyQuery = {}) => http.get<Page<Company>>('/companies', { params }).then((r) => r.data),
  get: (companyID: string) => http.get<Company>(`/companies/${id(companyID)}`).then((r) => r.data),
  mine: () => http.get<Company[]>('/companies/mine').then((r) => r.data),
  submit: (data: CompanyInput) => http.post<Company>('/companies', data).then((r) => r.data),
  update: (companyID: string, data: CompanyInput) => http.put<Company>(`/companies/${id(companyID)}`, data).then((r) => r.data),
  claim: (companyID: string, data: { kvkNumber: string; jobTitle: string; message?: string }) =>
    http.post<CompanyClaim>(`/companies/${id(companyID)}/claims`, data).then((r) => r.data),

  reviews: (companyID: string, page = 1) =>
    http.get<Page<Review>>(`/companies/${id(companyID)}/reviews`, { params: { page } }).then((r) => r.data),
  saveMyReview: (companyID: string, data: { rating: number; comment?: string }) =>
    http.put<Review>(`/companies/${id(companyID)}/reviews/mine`, data).then((r) => r.data),
  deleteMyReview: (companyID: string) => http.delete(`/companies/${id(companyID)}/reviews/mine`),
  reportReview: (companyID: string, reviewID: string, data: { reason: ReportReason; details?: string }) =>
    http.post(`/companies/${id(companyID)}/reviews/${id(reviewID)}/reports`, data),
}

export const adminApi = {
  companies: (status?: CompanyStatus, page = 1) =>
    http.get<Page<Company>>('/admin/companies', { params: { status, page } }).then((r) => r.data),
  setCompanyStatus: (companyID: string, status: CompanyStatus) =>
    http.patch<Company>(`/admin/companies/${id(companyID)}`, { status }).then((r) => r.data),
  claims: (status?: ClaimStatus, page = 1) =>
    http.get<Page<CompanyClaim>>('/admin/claims', { params: { status, page } }).then((r) => r.data),
  decideClaim: (claimID: string, status: Exclude<ClaimStatus, 'pending'>) =>
    http.patch<CompanyClaim>(`/admin/claims/${id(claimID)}`, { status }).then((r) => r.data),
  reports: (status?: ReportStatus, page = 1) =>
    http.get<Page<ReviewReport>>('/admin/review-reports', { params: { status, page } }).then((r) => r.data),
  decideReport: (reportID: string, action: 'dismiss' | 'hide_review') =>
    http.patch<ReviewReport>(`/admin/review-reports/${id(reportID)}`, { action }).then((r) => r.data),
}

export const moveApi = {
  list: () => http.get<Move[]>('/moves').then((r) => r.data),
  get: (moveID: string) => http.get<MoveDetail>(`/moves/${id(moveID)}`).then((r) => r.data),
  create: (data: MoveInput) => http.post<MoveDetail>('/moves', data).then((r) => r.data),
  update: (moveID: string, data: MoveInput) => http.put<Move>(`/moves/${id(moveID)}`, data).then((r) => r.data),
  remove: (moveID: string) => http.delete(`/moves/${id(moveID)}`),

  createTask: (moveID: string, data: TaskInput) =>
    http.post<MoveTask>(`/moves/${id(moveID)}/tasks`, data).then((r) => r.data),
  updateTask: (moveID: string, taskID: string, data: TaskInput) =>
    http.put<MoveTask>(`/moves/${id(moveID)}/tasks/${id(taskID)}`, data).then((r) => r.data),
  setTaskCompletion: (moveID: string, taskID: string, isCompleted: boolean) =>
    http.patch<MoveTask>(`/moves/${id(moveID)}/tasks/${id(taskID)}/completion`, { isCompleted }).then((r) => r.data),
  removeTask: (moveID: string, taskID: string) => http.delete(`/moves/${id(moveID)}/tasks/${id(taskID)}`),
}

export const noteApi = {
  list: (params: { category?: NoteCategory; moveID?: string; q?: string } = {}) =>
    http.get<Note[]>('/notes', { params }).then((r) => r.data),
  create: (data: NoteInput) => http.post<Note>('/notes', data).then((r) => r.data),
  update: (noteID: string, data: NoteInput) => http.put<Note>(`/notes/${id(noteID)}`, data).then((r) => r.data),
  remove: (noteID: string) => http.delete(`/notes/${id(noteID)}`),
}

export const dashboardApi = {
  get: () => http.get<Dashboard>('/dashboard').then((r) => r.data),
}

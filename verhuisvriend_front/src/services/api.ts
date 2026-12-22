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
}

// ---------- Catalogue ----------

export interface Neighborhood {
  id: string
  name: string
  city: string
  description?: string
  latitude: number
  longitude: number
  studentRating?: number
  averageRent?: number
  universityDistance?: number
  transportScore?: number
  safetyRating?: number
  amenities: string[]
  tags: string[]
  distanceKm?: number
}

export interface NeighborhoodQuery {
  q?: string
  city?: string
  maxRent?: number
  minRating?: number
  sort?: 'rating' | 'rent' | 'name'
  page?: number
  per?: number
}

export interface Company {
  id: string
  name: string
  description?: string
  email?: string
  phone?: string
  website?: string
  address?: string
  serviceAreas: string[]
  servicesOffered: string[]
  languagesSpoken: string[]
  startingPrice?: number
  averageRating?: number
  reviewCount: number
}

export interface CompanyQuery {
  q?: string
  city?: string
  language?: string
  sort?: 'rating' | 'price' | 'name'
}

export interface Review {
  id: string
  rating: number
  comment?: string
  authorName: string
  isMine: boolean
  createdAt?: string
  updatedAt?: string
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
}

export const neighborhoodApi = {
  list: (params: NeighborhoodQuery = {}) => http.get<Page<Neighborhood>>('/neighborhoods', { params }).then((r) => r.data),
  cities: () => http.get<string[]>('/neighborhoods/cities').then((r) => r.data),
  topRated: (limit = 6) => http.get<Neighborhood[]>('/neighborhoods/top-rated', { params: { limit } }).then((r) => r.data),
  nearby: (lat: number, lon: number, radius = 5, excludeID?: string) =>
    http.get<Neighborhood[]>('/neighborhoods/nearby', { params: { lat, lon, radius, excludeID } }).then((r) => r.data),
  get: (neighborhoodID: string) => http.get<Neighborhood>(`/neighborhoods/${id(neighborhoodID)}`).then((r) => r.data),
}

export const companyApi = {
  list: (params: CompanyQuery = {}) => http.get<Company[]>('/companies', { params }).then((r) => r.data),
  get: (companyID: string) => http.get<Company>(`/companies/${id(companyID)}`).then((r) => r.data),
  reviews: (companyID: string, page = 1) =>
    http.get<Page<Review>>(`/companies/${id(companyID)}/reviews`, { params: { page } }).then((r) => r.data),
  saveMyReview: (companyID: string, data: { rating: number; comment?: string }) =>
    http.put<Review>(`/companies/${id(companyID)}/reviews/mine`, data).then((r) => r.data),
  deleteMyReview: (companyID: string) => http.delete(`/companies/${id(companyID)}/reviews/mine`),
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

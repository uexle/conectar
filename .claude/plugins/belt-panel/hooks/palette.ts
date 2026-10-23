// Uma cor por etapa da esteira, na ordem em que a issue anda; o mesmo tom aparece no ponto da lista,
// no traço da fila e na barra. Tons médios: legíveis em fundo claro e escuro.
export const STAGE = {
  inbox: { label: 'Entrada', color: '#8F8E88' },
  waiting: { label: 'Espera dependência', color: '#B1B0AA' },
  specifying: { label: 'Spec', color: '#8E72DB' },
  ready: { label: 'Pronta', color: '#4A86E0' },
  running: { label: 'Andamento', color: '#D97757' },
  revising: { label: 'Correção', color: '#D6609A' },
  review: { label: 'Revisão', color: '#1FA79A' },
  owner: { label: 'Para você', color: '#E3A21A' },
  unfinalized: { label: 'Por finalizar', color: '#4BA866' },
} as const

export type StageKey = keyof typeof STAGE

// Ordem do fluxo: da entrada até o dono.
export const FLOW: StageKey[] = ['inbox', 'waiting', 'specifying', 'ready', 'running', 'revising', 'review', 'owner', 'unfinalized']

// Cores de estado, que não são etapas: sucesso, perigo e esmaecido.
export const OK = '#4BA866'
export const DANGER = '#E24B4A'
export const WARN = '#E3A21A'
export const IDLE = '#8F8E88'

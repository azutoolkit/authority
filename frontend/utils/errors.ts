import { toast } from 'vue-sonner'

export const messageOf = (error: unknown) => (error instanceof Error ? error.message : 'Something went wrong')

export function toastFailure(title: string, error: unknown) {
  toast.error(title, { description: messageOf(error) })
}

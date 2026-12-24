import { toast } from 'vue-sonner'

export function useCopy() {
  return async (text: string, what: string) => {
    try {
      await navigator.clipboard.writeText(text)
      toast.success(`${what} copied`)
    } catch {
      toast.error('Could not copy: select the text and copy it by hand')
    }
  }
}

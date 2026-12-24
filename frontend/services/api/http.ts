import { ApiError, type ApiErrorBody } from '~/types/api'

export type HttpMethod = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'
export type Query = Record<string, string | number | undefined | null>

export interface RequestOptions {
  query?: Query
  body?: unknown
}

export type Http = <T>(method: HttpMethod, path: string, options?: RequestOptions) => Promise<T>

interface FetchLikeError {
  status?: number
  statusCode?: number
  data?: unknown
  message?: string
}

/** Turns anything a failed request can throw into an ApiError with a stable `code`. */
export function toApiError(error: unknown): ApiError {
  if (error instanceof ApiError) return error
  const e = (error ?? {}) as FetchLikeError
  const status = e.status ?? e.statusCode ?? 0
  const body = e.data as Partial<ApiErrorBody> | undefined
  if (body?.error?.code) return new ApiError(body.error.code, body.error.message ?? body.error.code, status, body.error.details)
  if (status === 401) return new ApiError('unauthorized', 'Sign in first', 401)
  if (status === 0) return new ApiError('network', 'Could not reach the server.', 0)
  return new ApiError('http_error', `The server answered ${status}`, status)
}

/** The parts of a query that say something. */
export function filled(query: Query): Record<string, string | number> {
  return Object.fromEntries(Object.entries(query).filter((entry): entry is [string, string | number] => entry[1] !== undefined && entry[1] !== null && entry[1] !== ''))
}

/** The request function of the live driver. The header is what the server's CSRF guard asks of every change. */
export function createHttp(baseURL: string): Http {
  return async <T>(method: HttpMethod, path: string, options: RequestOptions = {}): Promise<T> => {
    try {
      return await $fetch<T>(path, {
        baseURL,
        method,
        query: options.query && filled(options.query),
        body: options.body as Record<string, unknown> | undefined,
        credentials: 'same-origin',
        responseType: 'json',
        retry: 0,
        headers: { Accept: 'application/json', 'X-Requested-With': 'authority' },
      })
    } catch (error) {
      throw toApiError(error)
    }
  }
}

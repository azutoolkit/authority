// Serves the built console at /ui/ the way the server does: files as they are, any other address the shell.
import { createReadStream, existsSync, statSync } from 'node:fs'
import { createServer } from 'node:http'
import { extname, join, normalize } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../.output/public/', import.meta.url))
const TYPES = { '.js': 'text/javascript', '.css': 'text/css', '.woff2': 'font/woff2', '.json': 'application/json' }

createServer((request, response) => {
  const path = normalize(new URL(request.url, 'http://localhost').pathname).replace(/^\/ui/, '')
  const file = join(root, path)
  const found = path.startsWith('/_nuxt/') && existsSync(file) && statSync(file).isFile()
  response.setHeader('Content-Type', found ? (TYPES[extname(file)] ?? 'application/octet-stream') : 'text/html')
  createReadStream(found ? file : join(root, '200.html')).pipe(response)
}).listen(Number(process.env.PORT ?? 3100), '127.0.0.1')

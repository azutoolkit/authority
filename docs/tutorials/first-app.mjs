// A web application in one file: people sign in with Authority, and it shows who they are.
//   CLIENT_ID=... CLIENT_SECRET=... node first-app.mjs
import { createHash, randomBytes } from 'node:crypto'
import { createServer } from 'node:http'

const issuer = process.env.ISSUER ?? 'http://localhost:4000'
const { CLIENT_ID: id, CLIENT_SECRET: secret } = process.env
const home = 'http://localhost:3000'
const callback = `${home}/callback`

const server = await (await fetch(`${issuer}/.well-known/openid-configuration`)).json()
const started = new Map() // state => what this browser has to prove. A real application keeps it in its session

function signIn(res) {
  const state = randomBytes(16).toString('base64url')
  const verifier = randomBytes(32).toString('base64url')
  started.set(state, verifier)
  const query = new URLSearchParams({
    response_type: 'code', client_id: id, redirect_uri: callback, scope: 'openid profile email', state,
    code_challenge: createHash('sha256').update(verifier).digest('base64url'), code_challenge_method: 'S256',
  })
  res.writeHead(302, { Location: `${server.authorization_endpoint}?${query}`, 'Set-Cookie': `state=${state}; HttpOnly; SameSite=Lax` }).end()
}

async function comeBack(req, res, query) {
  // Names come from people: a browser must not read them as HTML
  res.setHeader('Content-Type', 'text/plain; charset=utf-8').setHeader('X-Content-Type-Options', 'nosniff')
  const state = query.get('state')
  const verifier = started.get(state)
  // Without this anybody could make your browser finish a sign-in that they started
  if (!verifier || !(req.headers.cookie ?? '').split('; ').includes(`state=${state}`)) return res.writeHead(400).end('Start again')
  started.delete(state)
  if (query.has('error')) return res.end(query.get('error') === 'access_denied' ? 'You did not allow it' : 'It did not work. Start again')

  const answer = await fetch(server.token_endpoint, {
    method: 'POST',
    headers: { Authorization: `Basic ${Buffer.from(`${id}:${secret}`).toString('base64')}` },
    body: new URLSearchParams({ grant_type: 'authorization_code', code: query.get('code'), redirect_uri: callback, code_verifier: verifier }),
  })
  const tokens = await answer.json()
  if (!answer.ok) return res.writeHead(502).end(JSON.stringify(tokens))

  const person = await (await fetch(server.userinfo_endpoint, { headers: { Authorization: `Bearer ${tokens.access_token}` } })).json()
  res.end(JSON.stringify(person, null, 2))
}

createServer((req, res) => {
  const url = new URL(req.url, home)
  if (url.pathname === '/callback') return comeBack(req, res, url.searchParams)
  if (url.pathname === '/sign-in') return signIn(res)
  res.writeHead(200, { 'Content-Type': 'text/html' }).end('<a href="/sign-in">Sign in with Authority</a>')
}).listen(3000, () => console.log(`Open ${home}`))

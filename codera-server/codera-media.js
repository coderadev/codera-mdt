const fs = require('fs')
const path = require('path')
const crypto = require('crypto')

const ROOT = path.join(GetResourcePath(GetCurrentResourceName()), 'media')
const TICKET_MS = 180000
const MAX_BYTES = 6 * 1024 * 1024

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
}

fs.mkdirSync(ROOT, { recursive: true })

const tickets = new Map()

on('mdt:media:allow', (token) => {
  if (typeof token !== 'string' || !/^[a-f0-9]{32}$/.test(token)) return
  tickets.set(token, Date.now() + TICKET_MS)
})

on('mdt:media:remove', (file) => {
  if (typeof file !== 'string' || !/^[a-f0-9-]{36}\.jpg$/.test(file)) return
  fs.unlink(path.join(ROOT, file), () => {})
})

setInterval(() => {
  const now = Date.now()
  for (const [token, expires] of tickets) {
    if (expires < now) tickets.delete(token)
  }
}, 30000)

const reply = (res, status, body, headers = {}) => {
  res.writeHead(status, { ...CORS, ...headers })
  res.send(body)
}

const json = (res, status, body) => reply(res, status, JSON.stringify(body), { 'Content-Type': 'application/json' })

const isJpeg = (bytes) => bytes.length > 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff

const toBytes = (data) =>
  data instanceof ArrayBuffer || ArrayBuffer.isView(data) ? Buffer.from(data) : Buffer.from(String(data || ''), 'latin1')

SetHttpHandler((req, res) => {
  const url = String(req.path || '').split('?')[0]

  if (req.method === 'OPTIONS') return reply(res, 204, '')

  const upload = url.match(/^\/upload\/([a-f0-9]{32})$/)
  if (upload && req.method === 'POST') {
    const token = upload[1]
    const expires = tickets.get(token)
    if (!expires || expires < Date.now()) return json(res, 403, { ok: false, error: 'ticket' })
    tickets.delete(token)

    req.setDataHandler((data) => {
      try {
        const bytes = toBytes(data)
        if (bytes.length === 0 || bytes.length > MAX_BYTES || !isJpeg(bytes)) return json(res, 400, { ok: false, error: 'file' })

        const id = crypto.randomUUID()
        const file = `${id}.jpg`
        fs.writeFile(path.join(ROOT, file), bytes, (error) => {
          if (error) return json(res, 500, { ok: false, error: 'disk' })
          emit('mdt:media:stored', token, id, file)
          json(res, 200, { ok: true, id })
        })
      } catch {
        json(res, 400, { ok: false, error: 'file' })
      }
    }, 'binary')
    return
  }

  const media = url.match(/^\/media\/([a-f0-9-]{36})\.jpg$/)
  if (media && req.method === 'GET') {
    fs.readFile(path.join(ROOT, `${media[1]}.jpg`), (error, data) => {
      if (error) return reply(res, 404, '')
      res.writeHead(200, {
        ...CORS,
        'Content-Type': 'image/jpeg',
        'Content-Length': String(data.length),
        'Cache-Control': 'public, max-age=604800',
      })
      res.write(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength))
      res.send()
    })
    return
  }

  reply(res, 404, '')
})

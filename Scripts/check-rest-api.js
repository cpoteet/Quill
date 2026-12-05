'use strict'

// Checks Quill's REST calls against the local Studio site; usage and coverage: docs/wordpress-release-audit.md, "The REST check".

const fs = require('fs')
const os = require('os')
const path = require('path')

const args = process.argv.slice(2)
const write = args.includes('--write')
const credsPath = args.find(a => a !== '--write') ||
  path.join(os.homedir(), '.claude/wordpress-studio/local-studio-credentials.json')

let creds
try { creds = JSON.parse(fs.readFileSync(credsPath, 'utf8')) } catch (e) {
  console.error(`Cannot read credentials at ${credsPath}: ${e.message}`)
  process.exit(2)
}

const base = new URL(creds.site_url)
const LOCAL = ['localhost', '127.0.0.1', '[::1]']
if (!LOCAL.includes(base.hostname) && !base.hostname.endsWith('.localhost')) {
  console.error(`Refusing to run against ${base.hostname}: this check is for the local Studio site only.`)
  process.exit(2)
}
const auth = 'Basic ' + Buffer.from(`${creds.username}:${creds.application_password}`).toString('base64')

async function call(method, route, { query = {}, body, raw, headers = {} } = {}) {
  const url = new URL(`${base.origin}${base.pathname.replace(/\/$/, '')}/wp-json/${route}`)
  for (const [k, v] of Object.entries(query)) url.searchParams.set(k, v)
  // Same Accept as WordPressClient: WordPress then keeps PHP warnings out of the body (API/CLAUDE.md, QA #151).
  const res = await fetch(url, {
    method,
    headers: { Authorization: auth, Accept: 'application/json', ...(body ? { 'Content-Type': 'application/json' } : {}), ...headers },
    body: raw !== undefined ? raw : body ? JSON.stringify(body) : undefined,
  })
  const text = await res.text()
  let json
  try { json = JSON.parse(text) } catch { json = undefined }
  return { status: res.status, json, headers: res.headers, text }
}

const wp = (method, route, opts) => call(method, `wp/v2/${route}`, opts)

let failures = 0
let warnings = 0
const ok = msg => console.log(`  ✓ ${msg}`)
const fail = msg => { failures++; console.log(`  ✗ ${msg}`) }
const warn = msg => { warnings++; console.log(`  ! ${msg}`) }

function get(obj, dotted) {
  return dotted.split('.').reduce((o, k) => (o == null ? undefined : o[k]), obj)
}

// required: Quill's decoder throws without them. used: decoded with a fallback, so a missing one degrades silently.
function fields(label, obj, { required = [], used = [] }) {
  const missingReq = required.filter(k => get(obj, k) === undefined)
  const missingUsed = used.filter(k => get(obj, k) === undefined)
  if (missingReq.length) fail(`${label}: missing required ${missingReq.join(', ')}`)
  if (missingUsed.length) warn(`${label}: missing ${missingUsed.join(', ')} (Quill falls back to a default)`)
  if (!missingReq.length && !missingUsed.length) ok(`${label}: every field Quill reads is present`)
}

function expectStatus(label, res, ...codes) {
  if (codes.includes(res.status)) return true
  const code = res.json && res.json.code ? ` ${res.json.code}` : ''
  fail(`${label}: HTTP ${res.status}${code}`)
  return false
}

const POST_FIELDS = {
  required: ['id', 'title.rendered', 'status', 'date', 'modified', 'slug', 'link'],
  used: ['type', 'title.raw', 'content.raw', 'excerpt.raw', 'date_gmt', 'modified_gmt', 'author',
    'featured_media', 'categories', 'tags', 'comment_status', 'meta'],
}
const PAGE_FIELDS = { required: POST_FIELDS.required, used: [...POST_FIELDS.used.filter(f => f !== 'categories' && f !== 'tags'), 'parent'] }
const MEDIA_FIELDS = {
  required: ['id'],
  used: ['title.raw', 'source_url', 'media_type', 'mime_type', 'link', 'date', 'caption', 'alt_text', 'media_details'],
}

async function first(label, route, query, shape) {
  const res = await wp('GET', route, { query })
  if (!expectStatus(label, res, 200)) return undefined
  if (!Array.isArray(res.json)) { fail(`${label}: response is not an array`); return undefined }
  if (!res.headers.get('x-wp-totalpages')) fail(`${label}: no X-WP-TotalPages header (Quill pages with it)`)
  if (!res.json.length) { warn(`${label}: no items on the site, so its fields went unchecked`); return undefined }
  if (shape) fields(label, res.json[0], shape)
  return res.json[0]
}

async function readOnly() {
  console.log('Site discovery and profile')
  const index = await call('GET', '')
  if (expectStatus('GET /wp-json/', index, 200)) {
    const ns = index.json && index.json.namespaces
    Array.isArray(ns) && ns.includes('wp/v2') ? ok('namespaces include wp/v2') : fail('namespaces missing or without wp/v2')
    const authURL = get(index.json, 'authentication.application-passwords.endpoints.authorization')
    typeof authURL === 'string' ? ok('application-passwords authorization endpoint advertised')
      : fail('authentication.application-passwords.endpoints.authorization missing (browser approval login breaks)')
  }
  const profile = await call('GET', '', { query: { _fields: 'name,site_icon_url' } })
  if (expectStatus('GET /wp-json/?_fields=name,site_icon_url', profile, 200)) {
    fields('site profile', profile.json, { used: ['name'] })
  }

  console.log('Current user and unfiltered_html')
  const me = await wp('GET', 'users/me', { query: { context: 'edit' } })
  if (expectStatus('users/me', me, 200)) {
    fields('users/me', me.json, { required: ['id', 'capabilities'] })
    const cap = get(me.json, 'capabilities.unfiltered_html')
    typeof cap === 'boolean' ? ok(`capabilities.unfiltered_html is ${cap}`)
      : warn('capabilities.unfiltered_html is not a boolean; Quill reads it as false')
  }
  const links = await wp('GET', 'posts', { query: { context: 'edit', status: 'any', per_page: '1', _fields: 'id,_links' } })
  if (expectStatus('posts?_fields=id,_links', links, 200) && Array.isArray(links.json) && links.json.length) {
    const keys = Object.keys(links.json[0]._links || {})
    keys.some(k => k === 'wp:action-unfiltered-html' || k === 'https://api.w.org/action-unfiltered-html')
      ? ok('post _links carry action-unfiltered-html')
      : warn('post _links lack action-unfiltered-html; Quill will treat the user as unable to post scripts')
  }

  console.log('Posts, pages, media, taxonomies')
  await first('posts (sidebar list)', 'posts',
    { per_page: '1', page: '1', context: 'edit', status: 'publish,draft,private,future,pending' }, POST_FIELDS)
  const page = await first('pages (sidebar list)', 'pages',
    { per_page: '1', page: '1', context: 'edit', status: 'publish,draft,private,future,pending' }, PAGE_FIELDS)
  if (page) {
    const one = await wp('GET', `pages/${page.id}`, { query: { context: 'edit' } })
    if (expectStatus('pages/{id}?context=edit', one, 200)) fields('pages/{id}', one.json, PAGE_FIELDS)
  }
  const media = await first('media (library)', 'media', { per_page: '1', page: '1', context: 'edit' }, MEDIA_FIELDS)
  if (media) {
    const one = await wp('GET', `media/${media.id}`, { query: { context: 'edit' } })
    if (expectStatus('media/{id}?context=edit', one, 200)) {
      fields('media/{id}', one.json, MEDIA_FIELDS)
      if (one.json.media_type === 'image') {
        fields('media/{id} media_details', one.json.media_details || {}, { used: ['width', 'height', 'sizes'] })
      }
    }
  }
  await first('categories', 'categories', { per_page: '100', page: '1' }, { required: ['id', 'name', 'slug', 'count', 'parent'] })
  await first('tags', 'tags', { per_page: '100', page: '1' }, { required: ['id', 'name', 'slug', 'count'] })

  console.log('Link search and synced patterns')
  // A post result has subtype "post" or "page"; a term result carries its taxonomy in type and has no subtype.
  for (const [label, query, required, kinds, kindKey] of [
    ['search posts', { search: 'a', type: 'post', subtype: 'post,page', per_page: '5' },
      ['id', 'title', 'url', 'type', 'subtype'], ['post', 'page'], 'subtype'],
    ['search terms', { search: 'a', type: 'term', subtype: 'category,post_tag', per_page: '5' },
      ['id', 'title', 'url', 'type'], ['category', 'post_tag'], 'type'],
  ]) {
    const res = await wp('GET', 'search', { query })
    if (!expectStatus(label, res, 200)) continue
    if (!res.json.length) { warn(`${label}: no results for "a", fields unchecked`); continue }
    fields(label, res.json[0], { required })
    if (typeof res.json[0].title !== 'string') fail(`${label}: title is no longer a plain string`)
    const odd = res.json.map(r => r[kindKey]).filter(k => !kinds.includes(k))
    odd.length ? fail(`${label}: ${kindKey} ${odd.join(', ')} is not one of ${kinds.join(', ')}, which Quill maps`)
      : ok(`${label}: ${kindKey} is ${[...new Set(res.json.map(r => r[kindKey]))].join(', ')}`)
  }
  const blocks = await wp('GET', 'blocks', { query: { per_page: '1', status: 'publish', _fields: 'id,title,content.protected' } })
  if (expectStatus('blocks (synced patterns)', blocks, 200)) {
    if (!blocks.json.length) warn('blocks: no synced patterns on the site, fields unchecked')
    else fields('blocks', blocks.json[0], { required: ['id'], used: ['title.raw', 'content.protected'] })
  }
}

function footnotesJSON(text) {
  return JSON.stringify([{ content: text, id: 'rest-check-fn-1' }])
}

const NOTE_CONTENT = '<!-- wp:paragraph -->\n<p>REST check<sup data-fn="rest-check-fn-1" class="fn">' +
  '<a href="#rest-check-fn-1" id="rest-check-fn-1-link">1</a></sup></p>\n<!-- /wp:paragraph -->\n\n' +
  '<!-- wp:footnotes /-->'

// Quill's Preview runs only for drafts: autosave (which writes the draft itself and drops meta), then updateFootnotes.
async function previewRoundTrip(collection, label, created) {
  const extra = collection === 'posts' ? { categories: [], tags: [] } : { parent: 0 }
  const res = await wp('POST', collection, { body: {
    title: 'REST check — safe to delete', content: NOTE_CONTENT, excerpt: '', status: 'draft',
    comment_status: 'open', ...extra, meta: { footnotes: footnotesJSON('First') },
  } })
  if (!expectStatus(`create draft ${label}`, res, 201)) return
  const id = res.json.id
  created.push([collection, id])
  fields(`create draft ${label}`, res.json, collection === 'posts' ? POST_FIELDS : PAGE_FIELDS)
  get(res.json, 'meta.footnotes') === footnotesJSON('First') ? ok(`create draft ${label}: meta.footnotes stored`)
    : fail(`create draft ${label}: meta.footnotes not stored as sent`)

  const saved = await wp('PUT', `${collection}/${id}`, { body: {
    title: 'REST check saved — safe to delete', content: NOTE_CONTENT, excerpt: 'Saved', status: 'draft',
    comment_status: 'open', ...extra, meta: { footnotes: footnotesJSON('First') },
  } })
  if (expectStatus(`save the ${label} (update${label === 'post' ? 'Post' : 'Page'})`, saved, 200)) {
    fields(`save the ${label}`, saved.json, collection === 'posts' ? POST_FIELDS : PAGE_FIELDS)
    get(saved.json, 'title.raw') === 'REST check saved — safe to delete' && get(saved.json, 'excerpt.raw') === 'Saved'
      ? ok(`save the ${label}: title and excerpt stored`) : fail(`save the ${label}: title or excerpt not stored as sent`)
  }

  const upd = await wp('PUT', `${collection}/${id}`, { body: { meta: { footnotes: footnotesJSON('Second') } } })
  if (expectStatus(`updateFootnotes on the ${label}`, upd, 200)) {
    get(upd.json, 'meta.footnotes') === footnotesJSON('Second') ? ok(`updateFootnotes on the ${label}`)
      : fail(`updateFootnotes on the ${label}: meta.footnotes not updated`)
  }

  const previewContent = NOTE_CONTENT.replace('REST check', 'REST check previewed')
  const auto = await wp('POST', `${collection}/${id}/autosaves`, { body: {
    title: 'REST check — safe to delete', content: previewContent, excerpt: '', status: 'draft',
    comment_status: 'open', ...extra, meta: { footnotes: footnotesJSON('Preview') },
  } })
  if (expectStatus(`Preview ${label}: autosave`, auto, 200, 201)) {
    ok(`Preview ${label}: autosave accepted`)
    get(auto.json, 'meta.footnotes') === footnotesJSON('Preview')
      ? console.log(`  · the ${label} draft autosave now keeps meta; Preview's follow-up updateFootnotes may no longer be needed`)
      : console.log(`  · the ${label} draft autosave still drops meta, as Preview expects (updateFootnotes covers it)`)
  }
  const after = await wp('PUT', `${collection}/${id}`, { body: { meta: { footnotes: footnotesJSON('Preview') } } })
  expectStatus(`Preview ${label}: updateFootnotes`, after, 200)
  const back = await wp('GET', `${collection}/${id}`, { query: { context: 'edit' } })
  if (expectStatus(`Preview ${label}: read the draft back`, back, 200)) {
    get(back.json, 'content.raw') === previewContent ? ok(`Preview ${label}: the draft holds the previewed content`)
      : fail(`Preview ${label}: the draft does not hold the autosaved content, so Preview shows the old text`)
    get(back.json, 'meta.footnotes') === footnotesJSON('Preview') ? ok(`Preview ${label}: the draft holds the previewed footnotes`)
      : fail(`Preview ${label}: the draft does not hold the previewed footnotes`)
  }

  const trash = await wp('DELETE', `${collection}/${id}`, { query: { force: 'false' } })
  if (expectStatus(`trash ${label}`, trash, 200)) {
    get(trash.json, 'status') === 'trash' ? ok(`trash ${label} moves it to the Trash`) : fail(`trash ${label}: status is not trash`)
  }
  const again = await wp('DELETE', `${collection}/${id}`, { query: { force: 'false' } })
  again.status === 410 && get(again.json, 'code') === 'rest_already_trashed'
    ? ok(`trashing the ${label} again answers 410 rest_already_trashed, which Quill treats as done`)
    : fail(`trashing the ${label} again: HTTP ${again.status} ${get(again.json, 'code') || ''}; Quill expects 410 rest_already_trashed`)
}

// Big enough that WordPress makes its sub-sizes, which is what the 7.1 HEIC break stopped.
function gradientPNG(width, height) {
  const zlib = require('zlib')
  const row = 1 + width * 3
  const raw = Buffer.alloc(row * height)
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) raw.set([x % 256, y % 256, (x + y) % 256], y * row + 1 + x * 3)
  }
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data])
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length)
    const crc = Buffer.alloc(4); crc.writeUInt32BE(zlib.crc32(body))
    return Buffer.concat([len, body, crc])
  }
  const header = Buffer.alloc(13)
  header.writeUInt32BE(width, 0); header.writeUInt32BE(height, 4); header.set([8, 2, 0, 0, 0], 8)
  return Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), chunk('IHDR', header),
    chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))])
}

async function mediaRoundTrip(created) {
  const filename = `rest-check-${Date.now()}.png`
  const up = await wp('POST', 'media', { raw: gradientPNG(1600, 1000), headers: {
    'Content-Type': 'image/png',
    'Content-Disposition': `attachment; filename="${filename}"; filename*=UTF-8''${encodeURIComponent(filename)}`,
  } })
  if (!expectStatus('uploadMedia (a 1600×1000 PNG)', up, 201)) return
  const id = up.json.id
  created.push(['media', id])
  fields('uploadMedia', up.json, MEDIA_FIELDS)
  const details = up.json.media_details || {}
  const sizes = Object.keys(details.sizes || {})
  details.width === 1600 && details.height === 1000 ? ok('uploadMedia: width and height stored')
    : fail(`uploadMedia: media_details is ${details.width}×${details.height}, not 1600×1000`)
  sizes.length ? ok(`uploadMedia: sub-sizes generated (${sizes.join(', ')})`)
    : fail('uploadMedia: no sub-sizes generated, so inserted images have no smaller versions')

  const title = `REST check ${Date.now()}`
  for (const [label, body, key, expected] of [
    ['updateMediaAltText', { alt_text: 'REST check alt' }, 'alt_text', 'REST check alt'],
    ['updateMediaTitle', { title }, 'title.raw', title],
    ['updateMediaCaption', { caption: 'REST check caption' }, 'caption.raw', 'REST check caption'],
  ]) {
    const res = await wp('POST', `media/${id}`, { body })
    if (!expectStatus(label, res, 200)) continue
    fields(label, res.json, MEDIA_FIELDS)
    get(res.json, key) === expected ? ok(`${label}: ${key} saved`) : fail(`${label}: ${key} is ${JSON.stringify(get(res.json, key))}`)
  }

  const match = await wp('GET', 'media', { query: { include: `${id}`, search: title, per_page: '1', context: 'edit' } })
  if (expectStatus('mediaMatchesSearch', match, 200)) {
    Array.isArray(match.json) && match.json.some(m => m.id === id) ? ok('mediaMatchesSearch finds the item by its new title')
      : fail('mediaMatchesSearch: the item is not returned for its new title')
  }

  const del = await wp('DELETE', `media/${id}`, { query: { force: 'true' } })
  if (expectStatus('deleteMedia', del, 200)) {
    created.splice(created.findIndex(([c, i]) => c === 'media' && i === id), 1)
    get(del.json, 'deleted') === true ? ok('deleteMedia removes the attachment') : fail('deleteMedia: response does not say deleted')
  }
}

async function termRoundTrip(taxonomy, label, shape, created) {
  const name = `rest-check-${Date.now()}`
  const term = await wp('POST', taxonomy, { body: { name } })
  if (!expectStatus(`create ${label}`, term, 201)) return
  created.push([taxonomy, term.json.id])
  fields(`create ${label}`, term.json, shape)
  const dup = await wp('POST', taxonomy, { body: { name } })
  const existing = get(dup.json, 'data.term_id')
  dup.status === 400 && get(dup.json, 'code') === 'term_exists' && existing === term.json.id
    ? ok(`duplicate ${label} returns term_exists with data.term_id`)
    : fail(`duplicate ${label}: HTTP ${dup.status} ${get(dup.json, 'code')}; Quill expects term_exists with data.term_id`)
  const fetched = await wp('GET', `${taxonomy}/${term.json.id}`)
  if (expectStatus(`createTerm's follow-up GET ${taxonomy}/{id}`, fetched, 200)) fields(`GET ${taxonomy}/{id}`, fetched.json, shape)
}

async function writes() {
  const created = []
  try {
    console.log('Write round trip: a scratch post and page on the local site')
    await previewRoundTrip('posts', 'post', created)
    await previewRoundTrip('pages', 'page', created)
    console.log('Media: upload, edit, search, delete')
    await mediaRoundTrip(created)
    console.log('Terms: create, term_exists, fetch')
    await termRoundTrip('tags', 'tag', { required: ['id', 'name', 'slug', 'count'] }, created)
    await termRoundTrip('categories', 'category', { required: ['id', 'name', 'slug', 'count', 'parent'] }, created)
  } finally {
    for (const [collection, id] of created) await wp('DELETE', `${collection}/${id}`, { query: { force: 'true' } })
  }
}

;(async () => {
  console.log(`REST check against ${base.origin}${write ? ' (with writes)' : ' (read-only)'}`)
  try {
    // WordPress ignores a wrong application password and serves the request logged out, so ask who we are.
    const me = await wp('GET', 'users/me')
    if (me.status !== 200) {
      console.error(`The application password was not accepted (HTTP ${me.status} ${get(me.json, 'code') || ''}).` +
        ` Create a new one in wp-admin → Users → Profile and put it in ${credsPath}.`)
      process.exit(2)
    }
  } catch (e) {
    console.error(`Cannot reach ${base.origin}: ${e.message}. Is Studio running?`)
    process.exit(2)
  }
  await readOnly()
  if (write) await writes()
  const scope = write ? 'every REST call Quill makes' : 'every read Quill makes (writes need --write)'
  console.log(failures ? `\n✗ ${failures} failed, ${warnings} warnings` : `\n✓ ${scope} answered as Quill expects (${warnings} warnings)`)
  console.log("  Not covered here: the browser-approval login (authorize-application.php), and Quill's own HEIC conversion, which step 10 checks in the app.")
  process.exit(failures ? 1 : 0)
})()

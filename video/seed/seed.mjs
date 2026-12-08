#!/usr/bin/env node
// Fills the dedicated showcase Studio site from the story file (video/story.js), so the real Quill shows
// the same posts, pages and media as the stage. Local drafts live in Quill's own database, so they are
// not seeded. Never point this at the testing site (localhost:8881) or a live site.
//
//   node video/seed/seed.mjs --site ~/Studio/quill-showcase [--reset]
//
// Needs the photos from `render <repo-root> video/out/photos --export-photos`.

import { execFileSync } from 'node:child_process'
import { createRequire } from 'node:module'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const here = path.dirname(fileURLToPath(import.meta.url))
const Story = createRequire(import.meta.url)('../story.js')
const photosDir = path.resolve(here, '../out/photos')

const args = process.argv.slice(2)
const siteArg = args[args.indexOf('--site') + 1]
if (!args.includes('--site') || !siteArg) {
  console.error('usage: seed.mjs --site <path to the showcase Studio site> [--reset]')
  process.exit(2)
}
const site = path.resolve(siteArg.replace(/^~(?=\/)/, os.homedir()))
const reset = args.includes('--reset')

const PROTECTED = [path.join(os.homedir(), 'Dev/Studio'), path.join(os.homedir(), 'Studio/codex')]
if (PROTECTED.includes(site)) {
  console.error(`refusing to seed ${site}: that is a testing site, not the showcase site`)
  process.exit(2)
}

function wp(...cmd) {
  return execFileSync('studio', ['wp', '--path', site, ...cmd], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim()
}
const lastLine = out => out.split('\n').filter(Boolean).pop() ?? ''
const ids = out => lastLine(out).split(/\s+/).filter(x => /^\d+$/.test(x))

const MONTHS = { Jan: 1, Feb: 2, Mar: 3, Apr: 4, May: 5, Jun: 6, Jul: 7, Aug: 8, Sep: 9, Oct: 10, Nov: 11, Dec: 12 }
function postDate(meta) {
  const m = meta.match(/^([A-Z][a-z]{2}) (\d{1,2}), (\d{4})/)
  if (!m) throw new Error(`no date in "${meta}"`)
  const pad = n => String(n).padStart(2, '0')
  return `${m[3]}-${pad(MONTHS[m[1]])}-${pad(m[2])} 09:00:00`
}

if (reset) {
  for (const type of ['post', 'page', 'attachment']) {
    const found = ids(wp('post', 'list', `--post_type=${type}`, '--post_status=any', '--format=ids'))
    if (found.length) wp('post', 'delete', ...found, '--force')
  }
  for (const taxonomy of ['category', 'post_tag']) {
    // WordPress keeps the default category (Uncategorized); it can't be deleted.
    const found = ids(wp('term', 'list', taxonomy, '--format=ids')).filter(id => taxonomy !== 'category' || id !== '1')
    if (found.length) wp('term', 'delete', taxonomy, ...found)
  }
  console.log('reset')
}

const media = {}
for (const item of Story.uploads) {
  const file = path.join(photosDir, `${item.key}.png`)
  if (!fs.existsSync(file)) throw new Error(`missing ${file}: run render --export-photos first`)
  const id = Number(lastLine(wp('media', 'import', file, `--title=${item.title}`, `--alt=${item.alt}`, `--caption=${item.caption}`, '--porcelain')))
  media[item.key] = { id, src: lastLine(wp('post', 'get', String(id), '--field=guid')) }
}
console.log(`media: ${Object.keys(media).length}`)

for (const name of Story.categories) wp('term', 'create', 'category', name)
for (const name of Story.tags) wp('term', 'create', 'post_tag', name)
console.log(`terms: ${Story.categories.length} categories, ${Story.tags.length} tags`)

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'quill-seed-'))
const lookup = key => {
  if (!media[key]) throw new Error(`unknown media key ${key}`)
  return media[key]
}
function create(item, body) {
  const file = path.join(tmp, `${item.key}.html`)
  fs.writeFileSync(file, Story.resolve(body.html, lookup))
  const status = item.status === 'publish' ? 'publish' : 'draft'
  const id = lastLine(wp('post', 'create', file, `--post_type=${item.type}`, `--post_status=${status}`,
    `--post_title=${item.title}`, `--post_name=${item.key}`, `--post_date=${postDate(item.meta)}`, '--porcelain'))
  if (body.footnotes && body.footnotes !== '[]') wp('post', 'meta', 'update', id, 'footnotes', body.footnotes)
  console.log(`${item.type} ${id}: ${item.title} (${status})`)
  return id
}

create(Story.post, Story.post.finished())
for (const item of Story.posts.slice(1)) create(item, item)
for (const item of Story.pages) create(item, item)
fs.rmSync(tmp, { recursive: true, force: true })

// Stage still over its real-app reference: compare.html?still=hero&appearance=light
// The stage still (video/out/stills/<file>[-dark].webp) is the window plus a transparent margin; the
// reference (video/out/references/<still>[-dark].png) is the window alone, captured with
// `screencapture -o -l<id>` at 2x. Both are 2 pixels per point, so the reference sits at the margin.
// ?stills=<dir> reads the stage stills from another folder (for example ../../site/images).
// ?image=<path>&reference=<path> compares any two images instead, both the window alone at the same scale
// (the live demo's panes against Quill's: compare.html?image=../out/demo/outline.png&reference=../out/references/outline.png).
// &offset=<px> places the reference that many pixels in from the image's corner (default 0).

const params = new URLSearchParams(location.search)
const state = {
  still: params.get('still') in STILLS ? params.get('still') : 'hero',
  appearance: params.get('appearance') === 'dark' ? 'dark' : 'light',
  opacity: Number(params.get('opacity') ?? 50),
  difference: params.get('difference') === '1',
  region: params.get('region') || 'whole',
}
const stillsDir = params.get('stills') || '../out/stills'
const pair = params.get('image') && params.get('reference') ? { image: params.get('image'), reference: params.get('reference'), offset: Number(params.get('offset') || 0) } : null

const $ = sel => document.querySelector(sel)
const frame = $('#frame')
const stage = $('#stage')
const reference = $('#reference')

// Window-point boxes for each region, from the still's size and panes. Generous on purpose: the real
// app's sidebar and inspector are not exactly the stage's widths, and the box must hold both.
function regions(still) {
  const [w, h] = still.points
  const side = still.sidebar ? 270 : 0
  const inspector = still.inspector ? 300 : 0
  return {
    whole: [0, 0, w, h],
    sidebar: [0, 0, Math.max(side, 270), h],
    toolbar: [0, 0, w, 150],
    editor: [side, 90, w - inspector, h],
    inspector: [w - Math.max(inspector, 300), 0, w, h],
  }
}

// Any two images: the region is the whole image, zoomed to fit the view's width.
function syncPair() {
  if (stage.getAttribute('src') !== pair.image) stage.src = pair.image
  if (reference.getAttribute('src') !== pair.reference) reference.src = pair.reference
  reference.style.left = `${pair.offset}px`
  reference.style.top = `${pair.offset}px`
  reference.style.opacity = String(state.opacity / 100)
  frame.classList.toggle('difference', state.difference)
  const w = stage.naturalWidth || 1
  const h = stage.naturalHeight || 1
  const view = $('#view')
  const scale = Math.min(1, view.clientWidth / w)
  frame.style.width = `${w}px`
  frame.style.height = `${h}px`
  frame.style.transform = `scale(${scale})`
  frame.style.marginBottom = `${h * (scale - 1)}px`
  frame.style.marginRight = `${w * (scale - 1)}px`
  $('#opacity').value = String(state.opacity)
  $('#opacity-value').textContent = `${state.opacity}%`
  $('#difference').setAttribute('aria-pressed', String(state.difference))
  for (const id of ['#still', '#appearance', '#region']) $(id).closest('label, .group').hidden = true
  $('#note').textContent = `${pair.image} over ${pair.reference} · ${w}×${h} px · ${Math.round(scale * 100)}%`
}

function sync() {
  if (pair) return syncPair()
  const still = STILLS[state.still]
  const suffix = state.appearance === 'dark' ? '-dark' : ''
  const stageSrc = `${stillsDir}/${still.file}${suffix}.webp`
  const referenceSrc = `../out/references/${state.still}${suffix}.png`
  if (stage.getAttribute('src') !== stageSrc) stage.src = stageSrc
  if (reference.getAttribute('src') !== referenceSrc) reference.src = referenceSrc

  const m = still.margin * 2
  const [w, h] = still.points
  const canvas = [(w + 2 * still.margin) * 2, (h + 2 * still.margin) * 2]
  reference.style.left = `${m}px`
  reference.style.top = `${m}px`
  reference.style.opacity = String(state.opacity / 100)
  frame.classList.toggle('difference', state.difference)
  document.body.classList.toggle('dark', state.appearance === 'dark')

  // Zoom so the region fills the view's width (never past 2 screen pixels per image pixel).
  const [x0, y0, x1, y1] = regions(still)[state.region] || regions(still).whole
  const view = $('#view')
  const scale = Math.min(2, view.clientWidth / ((x1 - x0) * 2))
  frame.style.width = `${canvas[0]}px`
  frame.style.height = `${canvas[1]}px`
  frame.style.transform = `scale(${scale})`
  frame.style.marginBottom = `${canvas[1] * (scale - 1)}px`
  frame.style.marginRight = `${canvas[0] * (scale - 1)}px`
  view.scrollTo({ left: (m + x0 * 2) * scale, top: (m + y0 * 2) * scale })

  $('#still').value = state.still
  $('#opacity').value = String(state.opacity)
  $('#opacity-value').textContent = `${state.opacity}%`
  $('#difference').setAttribute('aria-pressed', String(state.difference))
  document.querySelectorAll('#appearance button').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.value === state.appearance)))
  document.querySelectorAll('#region button').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.value === state.region)))
  $('#note').textContent = `${still.file}${suffix} · ${w}×${h} pt · ${Math.round(scale * 100)}%`

  const query = new URLSearchParams({ still: state.still, appearance: state.appearance })
  if (state.region !== 'whole') query.set('region', state.region)
  if (params.get('stills')) query.set('stills', params.get('stills'))
  history.replaceState(null, '', `?${query}`)
}

function missing(img, what) {
  img.addEventListener('error', () => {
    const box = $('#missing')
    box.hidden = false
    box.textContent = `No ${what} at ${img.getAttribute('src')}. ${what === 'reference' ? 'Capture it (video/fidelity/capture.md).' : 'Render it (video/README.md, "Render the stills").'}`
  })
  img.addEventListener('load', () => { $('#missing').hidden = true })
}

$('#still').innerHTML = Object.keys(STILLS).map(name => `<option value="${name}">${name} (${STILLS[name].file})</option>`).join('')
$('#still').addEventListener('change', e => { state.still = e.target.value; sync() })
$('#opacity').addEventListener('input', e => { state.opacity = Number(e.target.value); sync() })
$('#difference').addEventListener('click', () => { state.difference = !state.difference; sync() })
document.querySelectorAll('#appearance button').forEach(b => b.addEventListener('click', () => { state.appearance = b.dataset.value; sync() }))
document.querySelectorAll('#region button').forEach(b => b.addEventListener('click', () => { state.region = b.dataset.value; sync() }))
window.addEventListener('resize', sync)
missing(stage, pair ? 'image' : 'stage still')
stage.addEventListener('load', sync)
missing(reference, 'reference')
sync()

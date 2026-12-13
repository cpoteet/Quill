const sentence = 'We climbed by headlamp for two hours. At sunrise, we had the ridge to ourselves.'
const ridge = new URL('tour/ridge.png', document.baseURI).href
const tent = new URL('tour/tent.png', document.baseURI).href
const move = (t, a, b) => Ease.sine(span(t, a, b))
const alpha = (node, v) => css($(node), { opacity: String(v), visibility: v ? 'visible' : 'hidden' })
const shift = (node, y, scale = 1, x = 0) =>
  css($(node), { transform: `translate(${x}px,${y}px) scale(${scale})` })
const arrive = (node, t, a, b, d = 0.52) => {
  const p = Ease.out(span(t, a, a + d)),
    q = move(t, b - 0.32, b)
  alpha(node, p * (1 - q))
  shift(node, (1 - p) * 48 - q * 27)
}
const position = (x, y, s) => [x - s * 520, y - s * 340, s]
const at = (x, y, u, v, s) => [x - u * s, y - v * s, s]
const clock = (t) =>
  kf(t, [
    [0, 6],
    [9.5, 6],
    [10, 16.2],
    [11.4, 17.95, Ease.linear],
    [12.15, 19.1, Ease.linear],
    [14.03, 21],
  ])
const onStage = async (t, time) => {
  const r = clock(t)
  const focus = move(time, 19.15, 19.81) * (1 - move(time, 26.58, 27.26))
  const card = move(time, 13.79, 14.67) * (1 - move(time, 19.02, 19.75))
  const insert = move(t, 11.45, 12.87) * (1 - move(time, 13.79, 14.67))
  css($('#viewport'), {
    clipPath: `inset(${focus * 296}px 0 0 ${card * 771}px round ${card * 33}px 0 0 ${card * 33}px)`,
  })
  css($('#window'), { height: Math.round(680 - focus * 177 + card * 118 + insert * 108) + 'px' })
  renderTitle(r)
  renderSidebar(r)
  renderToolbar(r)
  renderInspector(r)
  const hero = { ...IMAGE(Story.media[0]), attrs: { ...IMAGE(Story.media[0]).attrs, src: ridge }, content: [] }
  const photo = { ...IMAGE(DROP), attrs: { ...IMAGE(DROP).attrs, src: tent }, content: [] }
  const words = time >= 23.14 ? sentence : lead + typed(t, 5.42, 7.7, rough)
  const content = [hero, P(words)]
  if (t >= 12.15)
    content.push(...(time < 17.22 ? [photo, H2('Camp at dusk')] : [H2('Camp at dusk'), photo]), P(''))
  EditorDriver.setDoc({ type: 'doc', content })
  const caret = EditorDriver.posInTop(1, 'end')
  EditorDriver.select(caret)
  const scroll = move(t, 4.77, 5.48) * 108 + move(t, 12.15, 12.88) * (EditorDriver.blockTop(1) - 148)
  EditorDriver.setScroll(scroll + editScroll(time))
  EditorDriver.showCaret(caret, t >= 5.1 && t < 9.45 && blink(t, Math.min(t, 7.66)))
  EditorDriver.setDropOverlay(t >= 10.51 && t < 11.4)
  renderHUD(r)
  if (t >= 12.15 && t < 13.74) {
    const p = window01(t, 12.3, 13.57, 0.15)
    $('#toast-text').textContent = 'Image inserted'
    css($('#toast'), { opacity: String(p), transform: 'translate(-50%,0)' })
  }

  renderMenus(r)
  renderPointer(r)
  $('#drag-img').src = tent
  $('#featured-img').src = tent
  css($('#pointer'), { opacity: String(Math.max(window01(t, 10, 11.98, 0.22), window01(t, 13.84, 17.2, 0.2))) })
  if (t >= 7.9 && t < 9.55) {
    $('#toast-text').textContent = 'Saved locally'
    const p = window01(t, 7.9, 9.55, 0.28)
    css($('#toast'), { opacity: String(p), transform: `translate(-50%,${14 * (1 - p)}px)` })
  }
  if (
    !window.hydrated ||
    t < 0.01 ||
    (time >= 17.2 && time < 17.26) ||
    (time >= 23.13 && time < 23.18) ||
    (t >= 12.15 && t < 12.2)
  )
    await EditorDriver.settled()
  window.hydrated = true
  const land = at(960, 540, 650, 353, 3.08)
  const [x, y, z] = kf(time, [
    [0, at(960, 540, 661, 354, 3.31)],
    [2.09, land, Ease.linear],
    [3.29, position(960, 614, 1.22)],
    [4.77, position(960, 614, 1.22), Ease.linear],
    [5.56, at(960, 540, 650, 510, 2.64)],
    [7.6, at(960, 540, 650, 510, 2.64), Ease.linear],
    [8.28, at(960, 540, 650, 510, 2.64)],
    [9.3, at(960, 540, 650, 510, 2.64)],
    [10.03, position(1303, 540, 1.037)],
    [11.43, position(1303, 540, 1.037)],
    [12.91, at(960, 540, 520, 394, 1.212)],
    [13.74, at(960, 540, 520, 394, 1.212), Ease.linear],
    ...editCamera,
  ])
  window.pose = [x, y, z, card * 771, focus * 296, card * 33]
  css($('#camera'), { transform: `translate(${x}px,${y}px) scale(${z})` })
}
const stageIntro = async (time) => {
  const t = Math.min(time, 13.74)
  await ready
  if (!window.artReady) {
    await Promise.all([...document.querySelectorAll('#site img, #scenery img')].map((el) => el.decode()))
    window.artReady = true
  }
  await onStage(t, time)
  edits(time)
  alpha('#viewport', 1)
  alpha('#opening-shot', 1 - move(t, 1.99, 2.27))
  shift('#question', 14 - 14 * Ease.out(span(t, 0, 0.45)))
  const p = Ease.out(span(t, 0.22, 0.82))
  alpha('#question em', p)
  shift('#question em', 40 * (1 - p))
  arrive('#offline', t, 3.01, 4.99)
  arrive('#back', t, 9.82, 11.85, 0.46)
  for (const id of ['#site', '#send', '#final']) alpha(id, 0)
  await document.fonts.ready
}
const captureIntro = async (t) => {
  const layered = t >= 2.28
  document.body.classList.toggle('layers', layered)
  await stageIntro(t)
  if (!layered) return []
  const visible = ['offline', 'back', 'blocks', 'revise', 'send'].map((id) => $('#' + id).style.opacity).join(',')
  const freeze = t < 4.77 ? 1 : t > 7.8 && t < 7.9 ? 2 : t > 8.26 && t < 9.25 ? 3 : t > 18.32 && t < 18.94 ? 4 : 0
  return [...window.pose, visible, freeze]
}

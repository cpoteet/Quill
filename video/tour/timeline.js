const beat = (n) => 0.079 + n * (2 / 3)
const B = (n, value, ease = Ease.linear) => [beat(n), value, ease]
const finishLine = 'We fell asleep to the sound of a creek we never found.'
const bridge = 1645 / 60
const firstMap = [
  [0, 0],
  B(1, 0.68),
  B(3, 2.09),
  B(4, 3.29),
  B(6.4, 4.77),
  B(8, 5.56),
  B(11, 7.7),
  B(12, 8.31),
  B(12.7, 9.28),
  B(13.5, 10.03),
  B(15.5, 11.39),
  B(16, 12.17),
  B(16.92, 12.91),
  B(19, 13.74),
  B(20.25, 14.78),
  B(22.95, 15.62),
  B(25, 17.22),
  B(27, 18.94),
  B(28, 19.87),
  [20.49, 21.02],
  [21.4, 21.27],
  [22.21, 22.44],
  [22.89, 23.14],
  B(38, 25.92),
  B(39, 26.5),
  B(41, 27.24),
]
const edge = (s, begin, end) => Ease.sine(span(s, beat(begin), beat(end)))
function popLine(selector, s, n, d = 0.7) {
  const q = Ease.outQuint(span(s, beat(n), beat(n + d)))
  css($(selector), { opacity: String(q), transform: `translateY(${(1 - q) * 32}px)` })
}
async function firstHalf(s) {
  window.filmSecond = s
  const t = kf(s, firstMap)
  const data = await captureIntro(t)
  if (s < beat(4)) {
    popLine('#question em', s, 1)
    popLine('#opening-shot .signature', s, 2)
  }
  if (s >= beat(12.2) && s < beat(16.5)) {
    arrive('#back', s, beat(13.13), beat(15.97), 0.3)
    popLine('#back em', s, 13.65, 0.6)
  }
  if (!data.length) return []
  return [...window.pose, data[6] + (s > beat(12.2) && s < beat(16.5) ? s : ''), s >= 18.25 ? 0 : data[7]]
}
window.DURATION = 70.034292
window.capture = async (s) => {
  if (s < bridge) return firstHalf(s)
  return secondHalf(s)
}
const timelineKeys = [
  B(41, 30.91),
  B(43, 31.78),
  B(44.1, 32.3),
  B(45, 33.03),
  B(45.5, 33.4),
  B(51.28, 35.56),
  B(52.35, 36.2),
  B(53.4, 36.9),
  B(61, 37.01),
  B(62, 37.84),
  B(62.1, 38.05),
  B(63.14, 38.61),
  B(63.58, 39),
  B(64.56, 39.9),
  B(64.95, 42),
  B(65.61, 43.31),
  B(66.41, 43.9),
  B(67.02, 44.5),
  B(67.94, 45.2),
  B(68.56, 45.93),
  B(69.55, 46.59),
  B(70.62, 47.5),
  B(71.46, 48.01),
  B(72.06, 48.21),
  B(73.87, 48.4),
  B(74.5, 48.8),
  B(75.85, 48.94),
  B(76.71, 49.36),
  B(77.1, 49.51),
  B(78.08, 50.26),
  B(79.22, 50.95),
  B(79.62, 51.01),
  B(80, 51.63),
  B(81.9, 53.5),
]
const featuredPose = at(967, 540, 1040, 411, 2.54)
const sheetPose = at(960, 540, 842, 340, 1.5)
function featureStep(s) {
  const scroll = edge(s, 70.62, 71.46) * (1 - edge(s, 75.85, 76.71))
  const reveal = edge(s, 72.04, 72.65) * (1 - edge(s, 73.87, 74.49))
  const picked = s >= beat(73.87)
  const settingsScroll = $('#settings-scroll')
  const section = $('#featured-empty').previousElementSibling
  const top = section.offsetTop + settingsScroll.offsetTop
  css(settingsScroll, { transform: `translateY(${-Math.round(scroll * (top - 263))}px)` })
  css($('#featured-empty'), { display: picked ? 'none' : 'flex' })
  css($('#featured-set'), { display: picked ? 'block' : 'none', opacity: '1' })
  if (!$('#featured-img').src.endsWith('/ridge.png')) $('#featured-img').src = ridge
  css($('#sheet-layer'), { visibility: reveal ? 'visible' : 'hidden', opacity: String(reveal) })
  css($('#media-sheet'), { transform: `translateY(${(1 - reveal) * -32}px)` })
  css($('#window'), { clipPath: reveal ? `inset(0 ${198 * reveal}px 0 0 round 15px)` : 'none' })
  $('#btn-choose').classList.toggle('pressed', s >= beat(71.96) && s < beat(72.15))
  $('#ridge-thumbnail').classList.toggle('pressed', s >= beat(73.77) && s < beat(74.01))
  if (s > beat(70.59) && s <= beat(76.8)) {
    const tag = [838, 400],
      choose = [890, 318],
      image = [520, 249]
    const [px, py] = kf(s, [
      B(70.59, tag),
      B(71.14, [887, 390], Ease.sine),
      B(71.87, choose, Ease.sine),
      B(72.12, choose),
      B(72.75, [724, 345], Ease.sine),
      B(73.64, image, Ease.sine),
      B(73.99, image),
      B(74.59, [928, 438], Ease.sine),
      B(75.55, [927, 449], Ease.sine),
      B(76.76, pointOf('#status-popup', 0.4), Ease.sine),
    ])
    const click = [72.06, 73.87].some((n) => Math.abs(s - beat(n)) < 0.075)
    css($('#pointer'), { transform: `translate(${px - 5}px,${py - 3}px) scale(${click ? 0.82 : 1})` })
  }
  arrive('#feature-label', s, beat(70.98), beat(76.37), 0.28)
  popLine('#feature-label em', s, 71.32, 0.56)
}

const closeup = at(942, 115, 1040, 0, 2.74)
const evaluation = at(1830, 72, 1040, 0, 2.72)
const wide = position(960, 540, 1.36)
const closeLine = at(960, 540, 650, 518, 2.64)
const settings = at(967, 540, 1040, 321, 2.54)
const finalKeys = [
  B(41, at(960, 540, 650, 370, 1.62)),
  B(42, position(960, 540, 1.33), Ease.out),
  B(43.85, position(960, 540, 1.33)),
  B(44.95, evaluation, Ease.sine),
  B(51.5, evaluation),
  B(52.7, wide, Ease.sine),
  B(55.13, wide),
  B(56.32, closeLine, Ease.sine),
  B(60.7, closeLine),
  B(61.8, closeup, Ease.inOut),
  B(63.46, closeup),
  B(64.45, position(960, 540, 1.36), Ease.inOut),
  B(66.01, position(960, 540, 1.36)),
  B(66.83, settings, Ease.inOut),
  B(70.62, settings),
  B(71.46, featuredPose, Ease.sine),
  B(72.04, featuredPose),
  B(72.65, sheetPose, Ease.sine),
  B(73.87, sheetPose),
  B(74.49, featuredPose, Ease.sine),
  B(75.85, featuredPose),
  B(76.71, closeup, Ease.sine),
  B(79.42, closeup),
  B(80, position(960, 540, 1.36), Ease.sine),
]
function writeReview() {
  $('#eval-body p').textContent =
    'The opening puts us on the ridge at sunrise. The ending stops at the campsite photo.'
  const list = $('#eval-body ol')
  list.innerHTML =
    '<li>Add one detail the photo can’t show, like a sound from camp.</li><li>Keep it to one sentence to match the opening.</li>'
  $$('.eval-rows span').forEach((el, i) => (el.firstChild.textContent = String([0, 1, 0][i])))
}
async function reviewAndPublish(s) {
  const r = kf(s, timelineKeys)
  const reading = edge(s, 44.05, 44.94) * (1 - edge(s, 51.5, 52.62))
  const [x, y, z] = kf(s, finalKeys)
  const inset = reading * 1005
  window.pose = [x, y, z, inset, 0, reading * 48]
  css($('#viewport'), { clipPath: `inset(0 0 0 ${inset}px round ${reading * 48}px 0 0 ${reading * 48}px)` })
  css($('#camera'), { transform: `translate(${x}px,${y}px) scale(${z})` })
  css($('#window'), { height: '680px' })
  renderTitle(r)
  renderSidebar(r)
  renderToolbar(r)
  renderInspector(r)
  const landscape = (item, url, alt) => ({
    ...IMAGE(item),
    attrs: { ...IMAGE(item).attrs, src: url, alt },
    content: [],
  })
  const hero = landscape(Story.media[0], ridge, 'First light on the ridge')
  const lake = landscape(DROP, tent, 'Camp at dusk')
  const words = typed(s, beat(56.26), beat(59.5), finishLine)
  EditorDriver.setDoc({ type: 'doc', content: [hero, P(sentence), H2('Camp at dusk'), lake, P(words)] })
  const caret = EditorDriver.posInTop(4, 'end')
  const active = s > beat(54.89) && s < beat(60.95)
  EditorDriver.select(active ? caret : EditorDriver.posInTop(1, 0))
  EditorDriver.showSelection(null)
  EditorDriver.setPending(null, 0)
  EditorDriver.setDropOverlay(false)
  if (!window.secondReady) {
    writeReview()
    await EditorDriver.settled()
    window.secondReady = true
  }
  const top = EditorDriver.blockTop(1) - 40
  const bottom = EditorDriver.blockTop(4) - 390
  const begin = lerp(top - 16, top, edge(s, 41, 42))
  const scroll = lerp(begin, bottom, edge(s, 53.42, 54.49))
  EditorDriver.setScroll(scroll)
  EditorDriver.showCaret(caret, active && blink(s, Math.min(s, beat(59.5))))
  renderHUD(r)
  renderMenus(r)
  renderPointer(r)
  const pointer = Math.max(
    window01(s, beat(41.54), beat(44.82), 0.3),
    window01(s, beat(50.98), beat(55.26), 0.23),
    window01(s, beat(61.2), beat(64.57), 0.23),
    window01(s, beat(65.02), beat(79.63), 0.22),
  )
  css($('#pointer'), { opacity: String(pointer) })
  if (s > beat(50.95) && s < beat(55.46)) {
    const aim = pointOf('#btn-inspector')
    const end = EditorDriver.pointOfPos(caret)
    const [px, py] = kf(s, [
      B(51, [936, 267]),
      B(52.24, aim, Ease.inOut),
      B(52.45, aim),
      B(53.44, [626, 443], Ease.sine),
      B(54.83, end, Ease.sine),
    ])
    const down = s > beat(54.82) && s < beat(54.98)
    css($('#pointer'), { transform: `translate(${px - 5}px,${py - 3}px) scale(${down ? 0.8 : 1})` })
  }
  featureStep(s)
  if (r >= 38.05 && r < 38.65) css($('#tooltip'), { opacity: String(window01(r, 38.05, 38.65, 0.08)) })
  arrive('#review', s, beat(44.67), beat(51.78), 0.42)
  arrive('#draft', s, beat(61.63), beat(63.83), 0.32)
  arrive('#taxonomy', s, beat(66.61), beat(70.93), 0.36)
  arrive('#send', s, beat(76.48), beat(79.47), 0.36)
  popLine('#review em', s, 45.2)
  popLine('#draft em', s, 62)
  popLine('#taxonomy em', s, 66.93)
  popLine('#send em', s, 76.76)
  alpha('#viewport', 1 - edge(s, 81.32, 82.2))
}
function ending(s) {
  const story = Ease.outQuint(span(s, beat(81.32), beat(82.6)))
  const part = edge(s, 91.34, 92.22)
  const y = Math.round(1080 * (1 - story) - 1270 * edge(s, 84, 89.8))
  const right = Math.round(2000 - 2220 * part)
  const edgeX = right + 0.11 * y
  alpha('#site', s < beat(92.22) && story > 0 ? 1 : 0)
  shift('#site', y)
  css($('#site'), { clipPath: `polygon(0 0,${edgeX}px 0,${edgeX + 286}px 100%,0 100%)` })
  alpha('#outro', window01(s, beat(91.34), beat(92.22), 0.065))
  css($('#outro'), { transform: `translateX(${right + 124}px) skewX(6.28deg)` })
  alpha('#final', s >= beat(91.34) ? 1 : 0)
  css($('#final'), { zIndex: '2' })
  arrive('#final .signature', s, beat(92.03), 74, 0.57)
  arrive('#claim', s, beat(93.45), 74, 0.56)
  arrive('#action', s, beat(95.28), 74, 0.5)
  arrive('#reqs', s, beat(96), 74, 0.54)
  alpha('#fade', edge(s, 102.1, 104.68))
}
async function secondHalf(s) {
  await ready
  if (!window.loadedSecond) {
    for (const id of [
      '#opening-shot',
      '#offline',
      '#back',
      '#blocks',
      '#revise',
      '#review',
      '#draft',
      '#taxonomy',
      '#send',
      '#site',
      '#final',
      '#fade',
    ])
      alpha(id, 0)
    $('#fade').style.display = 'block'
    $('#fade').style.zIndex = '12'
    $('#site article').textContent = sentence
    $('#ending').textContent = finishLine
    await Promise.all([...document.querySelectorAll('#site img,#scenery img')].map((el) => el.decode()))
    window.loadedSecond = true
  }
  const layered = s < beat(81.32)
  document.body.classList.toggle('layers', layered)
  if (s < beat(82.25)) await reviewAndPublish(s)
  else {
    alpha('#viewport', 0)
    for (const caption of ['#review', '#send', '#taxonomy', '#draft', '#feature-label']) alpha(caption, 0)
  }
  if (s >= beat(81.3)) ending(s)
  if (!layered) return []
  const freeze = s > beat(45.75) && s < beat(50.9) ? 21 : 0
  return [
    ...window.pose,
    [...document.querySelectorAll('.lineup,.lineup em,.lineup small')].map((el) => el.style.cssText).join(''),
    freeze,
  ]
}

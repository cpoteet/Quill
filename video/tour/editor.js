const lead =
  'We left camp at four in the morning and climbed for two hours with our headlamps on. By the time we reached the top, the first light of the day was just beginning to turn the peaks gold. '
const rough = 'We were the only two people on the entire ridge that morning.'
const editScroll = (t) => move(t, 14, 14.8) * 16 - move(t, 19.03, 19.85) * 54 + move(t, 26.5, 27.92) * 38
const editCamera = [
  [14.78, at(1372, 540, 650, 462, 1.65)],
  [18.94, at(1372, 540, 650, 462, 1.65), Ease.linear],
  [19.87, at(960, 424, 650, 240, 2.54)],
  [26.5, at(960, 424, 650, 240, 2.54)],
  [27.24, at(960, 540, 650, 370, 1.62)],
]
function edits(t) {
  arrive('#blocks', t, 14.58, 19.04)
  arrive('#revise', t, 19.8, 26.65)
  if (t < 13.8 || t > 27.4) return
  const win = $('#editor-frame').contentWindow,
    doc = win.document
  const editor = win._tiptapEditor
  const tip = doc.getElementById('block-grip')
  const drop = doc.getElementById('block-drop-line')
  const layer = doc.getElementById('block-grip-layer')
  const target = editor.view.dom.children[2]
  const start = EditorDriver.posInTop(1, 0)
  const finish = EditorDriver.posInTop(1, 'end')
  const [sx, sy] = EditorDriver.pointOfPos(start)
  const [ex, ey] = EditorDriver.pointOfPos(finish)
  const moving = t >= 15.62 && t < 17.22
  const range = { from: 3, to: 4 }
  if (t >= 14.85 && t < 17.22) win._blockGrip.showFor(3)
  else win._blockGrip.hide()
  tip.classList.toggle('held', t > 15.39 && t < 17.22)
  const original = editor.view.dom.children[3]
  original.classList.toggle('block-drag-source', moving)

  const prev = editor.view.dom.children[1].getBoundingClientRect()
  const next = target.getBoundingClientRect()
  const mid = (prev.bottom + next.top) / 2
  const box = layer.getBoundingClientRect()
  css(drop, {
    display: t > 16.42 && moving ? 'block' : 'none',
    top: mid - box.top - 1 + 'px',
    left: next.left - box.left + 'px',
    width: next.width + 'px',
  })
  const [gx, gy] = EditorDriver.pointOfSelector('#block-grip')
  const endY = mid + 100
  const [mx, my] = kf(t, [
    [14.83, [563, 541]],
    [15.46, [gx, gy]],
    [15.68, [gx, gy]],
    [16.87, [412, endY], Ease.sine],
    [17.21, [412, endY]],
    [17.22, [412, sy + 55]],
    [18.14, [634, sy + 62]],
  ])
  if (moving) {
    const card = win._gripDragCard(editor.state.doc, range)
    css(card, { left: mx - 260 - 12 + 'px', top: my - 100 - 12 + 'px', zIndex: '150', opacity: '.96' })
  } else doc.getElementById('block-drag-card')?.remove()
  const a = window.filmSecond
  const dragStart = 19.12
  const dragEnd = 20.49
  const p = move(a, dragStart, dragEnd)
  const drag = [lerp(sx - 1, ex + 3, p), lerp(sy, ey + 1, p) + Math.sin(Math.PI * p) * 3.7]
  const selecting = a >= dragStart && a < dragEnd
  const offset = selecting ? clamp(EditorDriver.posAtPoint(drag) ?? start, start, finish) : finish
  EditorDriver.showSelection(a >= dragStart && t < 25.92 ? [start, offset] : null)
  EditorDriver.setPending(
    moving ? 3 : a >= 22.21 && t < 23.14 ? 1 : null,
    moving ? 0.32 : 0.55 + 0.25 * Math.cos((a - 22.21) * 9),
  )
  const ctx = $('#context-menu')
  const aim = [sx + 298, sy + 17]
  const showMenu = a >= 21.4 && a < 22.21
  css(ctx, { opacity: showMenu ? '1' : '0', transform: `translate(${aim[0]}px,${aim[1]}px)` })
  $('#menu-shorter').classList.toggle('hover', a >= 21.9 && showMenu)
  const bar = window01(t, 23.16, 26.1, 0.23)
  css($('#ai-bar'), { opacity: String(bar), transform: `translate(-50%,${(1 - bar) * 10}px)` })
  $('#ai-accept').classList.toggle('pressed', t >= 25.75 && t < 25.93)
  const [ax, ay] = pointOf('#ai-accept')
  const route = [
    [18.29, [sx + 154, sy + 86]],
    [18.96, [sx - 1, sy], Ease.sine],
    [dragStart, [sx - 1, sy]],
    [dragEnd, [ex + 3, ey + 1], Ease.sine],
    [20.85, [ex + 3, ey + 1]],
    [21.31, aim, Ease.sine],
    [21.53, aim],
    [22.02, pointOf('#menu-shorter', 0.48), Ease.sine],
    [22.26, pointOf('#menu-shorter', 0.48)],
    [22.83, [830, sy + 130], Ease.sine],
    [24.71, [830, sy + 130]],
    [25.24, [ax, ay], Ease.sine],
    [25.63, [ax, ay]],
    [26.21, [778, 483]],
  ]
  const [px, py] = t < 19 ? [mx, my] : selecting ? drag : kf(a, route)
  const opacity = Math.max(window01(t, 14.83, 18.28, 0.24), window01(a, 18.29, 26.26, 0.3))
  css($('#pointer'), {
    opacity: String(opacity),
    transform: `translate(${px - 5}px,${py - 3}px) scale(${moving ? 0.93 : 1})`,
  })
}

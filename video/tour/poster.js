window.capture = async () => {
  await ready
  await onStage(4, 30)
  for (const id of ['#site', '#final', '#toast', '#pointer', '.lineup']) {
    $$(id).forEach(element => css(element, { visibility: 'hidden' }))
  }
  $('#question').innerHTML = 'Write for<br>WordPress.<br><em>Even offline.</em>'
  $('#opening-shot .signature').insertAdjacentText('beforeend', ' for Mac')
  css($('#camera'), { transform: 'translate(831px,209px) scale(.975)' })
  await EditorDriver.settled()
  return []
}

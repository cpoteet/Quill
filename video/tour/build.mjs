import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'

const read = file => readFileSync(file, 'utf8')
let page = read('index.html')
function insert(marker, replacement) {
  if (!page.includes(marker)) throw new Error(`Missing stage element: ${marker}`)
  page = page.replace(marker, () => replacement)
}

insert('<head>', '<head>\n  <base href="../../">')
insert('</head>', '  <link rel="stylesheet" href="tour/tour.css">\n</head>')
page = page.replaceAll('<img ', '<img decoding="sync" ')
insert('<img decoding="sync" id="featured-img" alt="">', `<img decoding="sync" id="featured-img" alt="">
                  <div id="featured-alt">Alt text: First light on the ridge</div>`)
insert('          <div id="drag-ghost">', read('tour/picker.html') + '          <div id="drag-ghost">')
insert('<div id="fade"></div>', '<div id="fade"></div>\n' + read('tour/scenes.html'))
insert('</body>', `  <script src="tour/intro.js"></script>
  <script src="tour/editor.js"></script>
  <script src="tour/timeline.js"></script>
</body>`)

if (process.argv[2] === 'poster') {
  insert('</head>', '  <link rel="stylesheet" href="tour/poster.css">\n</head>')
  insert('</body>', '  <script src="tour/poster.js"></script>\n</body>')
}

mkdirSync('out/tour', { recursive: true })
writeFileSync('out/tour/index.html', page)

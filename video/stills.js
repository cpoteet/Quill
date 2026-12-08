// The site's product images as named states of the stage: each is the window alone, at its own size and
// pane set, showing the content of one moment in the timeline (render --still-set; design in
// docs/superpowers/specs/2026-12-06-showcase-stage-design.md, "The renderer's stills mode").
//
//   points     window size in points (the site's current sizes; the hero at the live demo's 1040×680)
//   margin     transparent margin around the window for its shadow, in points, on every side
//   sidebar    'posts' | 'drafts' | 'media' | null (sidebar hidden)
//   inspector  'settings' | 'evaluate' | 'media' | null
//   moment     timeline seconds whose content (post, toolbar, status) the still shows
//   scroll     'top' | pixels | { block, offset: points of editor above that block }
//   caret      [block, offset, nth textblock] or null
//   (a block is a top-level child's index, or 'closing+N': the Nth block of the section the write beat types)
//   extra      'change-bar': mark the paragraph Shorter rewrote, against the post as saved before it
const STILLS = {
  hero: {
    file: 'hero-editor',
    points: [1040, 680],
    margin: 48,
    sidebar: 'posts',
    inspector: null,
    moment: 42.7,
    scroll: { block: 4, offset: 24 },
    caret: null,
  },
  editor: {
    file: 'blocks-view',
    points: [1290, 710],
    margin: 48,
    sidebar: 'drafts',
    inspector: null,
    moment: 15.4,
    scroll: { block: 'closing', offset: 147 },
    caret: ['closing+2', 'end', 1],
  },
  claude: {
    file: 'evaluate-view',
    points: [1094, 663],
    margin: 48,
    sidebar: null,
    inspector: 'evaluate',
    moment: 35.5,
    scroll: { block: 7, offset: 30 },
    caret: null,
  },
  offline: {
    file: 'draft-view',
    points: [1186, 652],
    margin: 48,
    sidebar: 'drafts',
    inspector: null,
    moment: 37.5,
    scroll: { block: 1, offset: 30 },
    caret: null,
    extra: ['change-bar'],
  },
  media: {
    file: 'media-view',
    points: [1186, 652],
    margin: 48,
    sidebar: 'media',
    inspector: 'media',
    moment: 23.8,
    scroll: 'top',
    caret: null,
  },
}

if (typeof module !== 'undefined') module.exports = STILLS

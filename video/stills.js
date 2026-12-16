// The site's product images as named states of the stage: each is the window alone, at its own size and
// pane set, showing the content of one moment in the timeline (render --still-set; design in
// docs/superpowers/specs/2026-12-06-showcase-stage-design.md, "The renderer's stills mode").
//
//   points     window size in points (the four steps share 1186×652 so they show at one size on the site;
//              the hero at the live demo's 1040×680)
//   margin     transparent margin around the window for its shadow, in points, on every side
//   sidebar    'posts' | 'drafts' | 'media' | null (sidebar hidden)
//   inspector  'settings' | 'evaluate' | 'media' | null
//   moment     timeline seconds whose content (post, toolbar, status) the still shows
//   scroll     'top' | pixels | { block, offset: points of editor above that block }
//   caret      [block, offset, nth textblock] or null
//   (a block is a top-level child's index, or 'closing+N': the Nth block of the section the write beat types)
//   extra      'change-bar': mark the paragraph Shorter rewrote, against the post as saved before it
//   half       also write <file>-1x(-dark).webp, drawn again at 1 pixel per point rather than shrunk from the
//              2x one, for the site's srcset: the hero, which phones and narrower windows show at well under
//              1 pixel per point, and the four steps, which a screen at 100% or 125% (most Windows laptops)
//              shows at 0.8 or 1 device pixel per point. The phone close-ups inherit it from their step: a
//              desktop window under 820 px wide shows them at about 0.77 px per point
//   crop       [x, y, width, height] in window points: write only that region of the window, at its full
//              size, with no margin or shadow (the phone close-ups; a window can't be narrower than the
//              app's own 900-point minimum, so a phone gets a detail of a real-size window instead)
const STILLS = {
  hero: {
    file: 'hero-editor',
    points: [1040, 680],
    margin: 48,
    sidebar: 'posts',
    inspector: null,
    moment: 42.7,
    scroll: { block: 3, offset: 24 },
    caret: null,
    half: true,
  },
  editor: {
    file: 'blocks-view',
    points: [1186, 652],
    margin: 48,
    sidebar: 'drafts',
    inspector: null,
    moment: 15.4,
    scroll: { block: 'closing', offset: 125 },
    caret: ['closing+2', 'end', 1],
    half: true,
  },
  claude: {
    file: 'evaluate-view',
    points: [1186, 652],
    margin: 48,
    sidebar: null,
    inspector: 'evaluate',
    moment: 35.5,
    scroll: { block: 7, offset: 30 },
    caret: null,
    half: true,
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
    half: true,
  },
  published: {
    file: 'published-view',
    points: [1186, 652],
    margin: 48,
    sidebar: 'posts',
    inspector: 'settings',
    moment: 53.7,
    scroll: 'top',
    caret: null,
    half: true,
  },
}

// The phone close-ups: each step's still, cropped to the part its step is about. All four share one
// crop size, 600×560, so the steps show at one size on phones.
STILLS.editorPhone = { ...STILLS.editor, file: 'blocks-view-phone', crop: [385, 92, 600, 560] }
// The media crop can't reach the grid's first column, so it selects a tile it shows (mediaSelected, a
// Story.media key), and the inspector describes that one.
STILLS.mediaPhone = { ...STILLS.media, file: 'media-view-phone', crop: [576, 60, 600, 560], mediaSelected: 'frozen-tarn' }
STILLS.claudePhone = { ...STILLS.claude, file: 'evaluate-view-phone', crop: [586, 50, 600, 560] }
STILLS.publishedPhone = { ...STILLS.published, file: 'published-view-phone', crop: [0, 0, 600, 560] }

if (typeof module !== 'undefined') module.exports = STILLS

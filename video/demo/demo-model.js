// The live demo's state, with no DOM: its items and lists, which item each list has open, the edits a
// visitor leaves behind when switching, and the masthead's Continue Writing leads. Each rule follows the
// app: Masthead.leads and AppState.openFromMasthead (Sources/QuillKit/App/). Every function returns a new
// state and leaves the one it was given alone.
//
// A classic script: demo.js reads `DemoModel` by bare identifier; Node requires it.

const DemoModel = (() => {
  const LISTS = ['posts', 'pages', 'drafts']
  const LEAD_LIMIT = 3

  // The demo's media: the generated photos, with IDs from 1000 (the stage uses 900, the seed real attachments).
  function defaultLookup(story) {
    return key => {
      const item = story.media.find(m => m.key === key)
      return { id: 1000 + item.photo, src: typeof Photos !== 'undefined' ? Photos.library[item.photo] : '' }
    }
  }

  function createState(story, lookup = defaultLookup(story)) {
    const items = {}
    const lists = {}
    const sources = { posts: story.posts, pages: story.pages, drafts: story.drafts }
    for (const list of LISTS) {
      lists[list] = sources[list].map(source => {
        const html = story.resolve(source.html, lookup)
        const footnotes = source.footnotes || '[]'
        items[source.key] = {
          key: source.key,
          title: source.title,
          meta: source.meta,
          status: source.status,
          type: source.type,
          list,
          html,
          footnotes,
          saved: { html, footnotes },
          ...(source.editedAt ? { editedAt: source.editedAt } : {}),
          ...(source.edited ? { edited: source.edited } : {}),
        }
        return source.key
      })
    }
    const first = story.post.key
    return {
      items,
      lists,
      tab: 'posts',
      opened: { posts: first, pages: null, drafts: null },
      openKey: first,
      stash: {},
      inspector: null,
      // The one post Evaluate's recording is about.
      aiKey: story.post.key,
      now: story.now,
      today: story.today,
    }
  }

  // The tab a list's item lives in, and what it shows: the item that list last had open, if any. The
  // media inspector belongs to the Media tab, and the editor's panes to an open item.
  function showTab(state, tab) {
    const openKey = tab === 'media' ? null : state.opened[tab] ?? null
    let inspector = state.inspector
    if (tab === 'media' ? inspector !== 'media' : inspector === 'media' || !openKey) inspector = null
    return { ...state, tab, openKey, inspector: keepEvaluate(state, inspector, openKey) }
  }

  // The recorded review is the trip post's, so the Evaluate pane closes on any other post.
  function keepEvaluate(state, inspector, key) {
    return inspector === 'evaluate' && key !== state.aiKey ? null : inspector
  }

  // Opening an item from any list or the masthead selects it in its own list (openFromMasthead).
  function open(state, key) {
    const list = state.items[key].list
    return { ...state, tab: list, opened: { ...state.opened, [list]: key }, openKey: key, inspector: keepEvaluate(state, state.inspector, key) }
  }

  // A visitor's edits to an item, kept while they look at another; content equal to the saved one clears it.
  function stash(state, key, content) {
    const next = { ...state.stash }
    const saved = state.items[key].saved
    if (content.html === saved.html && content.footnotes === saved.footnotes) delete next[key]
    else next[key] = { html: content.html, footnotes: content.footnotes }
    return { ...state, stash: next }
  }

  // The content an item opens with: the visitor's edits if it has any, else as saved.
  function contentOf(state, key) {
    return state.stash[key] || state.items[key].saved
  }

  function statusLabel(status) {
    return status === 'publish' ? 'Published' : 'Draft'
  }

  // Masthead.leads: what Continue Writing lists for a tab, newest first, remote before local on a tie.
  function leads(state, tab) {
    const all = Object.values(state.items)
    const stashed = item => !!state.stash[item.key]
    let remote
    let local
    if (tab === 'posts') {
      remote = all.filter(i => i.list === 'posts' && (stashed(i) || i.status === 'draft'))
        .concat(all.filter(i => i.list === 'pages' && stashed(i)))
      local = all.filter(i => i.status === 'local')
    } else if (tab === 'pages') {
      remote = all.filter(i => i.list === 'pages' && (stashed(i) || i.status === 'draft'))
      local = all.filter(i => i.status === 'local' && i.type === 'page')
    } else if (tab === 'drafts') {
      remote = []
      local = all.filter(i => i.status === 'local')
    } else {
      return []
    }
    const order = key => Object.values(state.lists).flat().indexOf(key)
    const rows = [
      ...remote.map(item => ({
        item,
        remote: true,
        edited: stashed(item) ? state.now : item.editedAt,
        detail: stashed(item) ? `${statusLabel(item.status)} · unsaved changes on this Mac` : `Draft · edited ${item.edited}`,
      })),
      ...local.map(item => ({
        item,
        remote: false,
        edited: item.editedAt,
        detail: `${item.type === 'page' ? 'Page' : 'Post'} draft · on this Mac · edited ${item.edited}`,
      })),
    ].filter(row => row.edited)
    rows.sort((a, b) => {
      if (a.edited !== b.edited) return a.edited > b.edited ? -1 : 1
      if (a.remote !== b.remote) return a.remote ? -1 : 1
      return order(a.item.key) - order(b.item.key)
    })
    return rows.slice(0, LEAD_LIMIT).map(row => ({ key: row.item.key, detail: row.detail }))
  }

  // PostEditorView.publishButtonTitle and publishButtonIcon, for the status Post Settings holds.
  function publishButton(item, settingsStatus) {
    const local = item.status === 'local'
    const publishedRemote = item.status === 'publish'
    if (settingsStatus === 'draft') {
      return { title: local ? 'Save to WordPress' : publishedRemote ? 'Switch to Draft' : 'Save Draft', icon: 'publish-draft' }
    }
    return publishedRemote ? { title: 'Update', icon: 'publish-update' } : { title: 'Publish', icon: 'publish' }
  }

  // PostEditorView.toastMessage.
  function toastMessage(status, isLocal, isPublishedRemote) {
    if (status === 'publish') return isPublishedRemote ? 'Updated' : 'Published'
    return isLocal ? 'Saved to WordPress' : 'Draft saved'
  }

  // The item's content becomes what it was saved as, and its stash goes.
  function settle(state, key, changes) {
    const content = contentOf(state, key)
    const stash = { ...state.stash }
    delete stash[key]
    const item = { ...state.items[key], ...changes, saved: { html: content.html, footnotes: content.footnotes } }
    return { ...state, items: { ...state.items, [key]: item }, stash }
  }

  // Save to WordPress, Save Draft, Publish, Update or Switch to Draft. A local draft is created on the site:
  // it leaves Drafts for the front of Posts or Pages, which becomes its tab (the app's local-draft save).
  function save(state, key, settingsStatus) {
    const item = state.items[key]
    const local = item.status === 'local'
    const meta = `${state.today} · ${statusLabel(settingsStatus)}`
    // The plain message: Quill names the post (“Title”: Published) only when the save finishes after a switch away.
    const toast = toastMessage(settingsStatus, local, item.status === 'publish')
    if (!local) return { state: settle(state, key, { status: settingsStatus, meta }), toast }

    const home = item.type === 'page' ? 'pages' : 'posts'
    let next = settle(state, key, { status: settingsStatus, meta, list: home })
    next = {
      ...next,
      lists: { ...next.lists, drafts: next.lists.drafts.filter(k => k !== key), [home]: [key, ...next.lists[home]] },
      opened: { ...next.opened, drafts: next.opened.drafts === key ? null : next.opened.drafts, [home]: key },
      tab: home,
      openKey: key,
    }
    return { state: next, toast }
  }

  function saveLocally(state, key) {
    return { state: settle(state, key, {}), toast: 'Saved locally' }
  }

  // One inspector pane at a time: the open one closes it, another replaces it.
  function toggleInspector(state, pane) {
    return { ...state, inspector: state.inspector === pane ? null : pane }
  }

  // Evaluate and Make Shorter replay Claude's recorded output (story.ai), which is about the trip post.
  function aiEnabled(story, key) {
    return key === story.post.key
  }

  const squash = text => text.replace(/\s+/g, ' ').trim()

  // Make Shorter's recording rewrote the opening paragraph as written, so it is offered only while it is.
  function shorterAvailable(story, key, paragraphText) {
    return aiEnabled(story, key) && squash(paragraphText) === squash(story.ai.shorter.source)
  }

  return { createState, showTab, open, stash, contentOf, leads, statusLabel, publishButton, save, saveLocally, toggleInspector, aiEnabled, shorterAvailable }
})()

if (typeof module !== 'undefined') module.exports = DemoModel

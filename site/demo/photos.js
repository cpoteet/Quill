// The story's photos: one per Story.media entry, video/photos/<key>.webp (1536 × 1024). Each is an
// absolute URL, because the editor runs in an iframe and would resolve a relative src against
// editor.html instead of this page. The live demo's build copies photos/ next to its window.
const Photos = {
  get library() {
    return Story.media.map(item => new URL(`photos/${item.key}.webp`, document.baseURI).href)
  },
}

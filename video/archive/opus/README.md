# The original tour (Opus cut)

This folder keeps the first intro video, which was on the website until December 2026: the 68-second tour with music and interface sounds. The [current 1:10 tour](../../tour/README.md) replaced it. The files here aren't published; the site plays only what is in `site/video/`.

- `quill-intro.mp4`: the video as it was on the site
- `quill-intro-poster.webp`: its poster

Nothing here needs editing, and no script reads these files.

## Put it back on the site

Run these from the repository root.

1. Copy the two files over the current ones:

   ```sh
   cp video/archive/opus/quill-intro.mp4 video/archive/opus/quill-intro-poster.webp site/video/
   ```

2. Restore the text that describes the video. In `site/index.html`, only the "What the video shows" list and the line about audio under it (`#tour-summary`) changed. Copy that block back from the last commit with the original tour:

   ```sh
   git show 2fc24c2:site/index.html | sed -n '/id="tour-summary"/,/<\/details>/p'
   ```

3. Open the homepage, follow the "Watch the one-minute tour" link and play the video.
4. Deploy the site (`site/CLAUDE.md`, "Deploying").

The current tour isn't lost by doing this. Git keeps its files, and `video/tour/` can render it again. Its exports take their music from `video/assets/audio.mp3`, so having the original video back in `site/video/` doesn't change them.

## Change it

This video can be edited and rendered again. The stage it came from is still in `video/` and still makes the site's product images. See "Render the original tour" in [video/README.md](../../README.md). A new render replaces the copy on the site only if you copy it there, so it doesn't touch the current tour.

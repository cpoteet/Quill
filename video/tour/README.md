# Editing the Quill tour

The website plays [quill-intro.mp4](../../site/video/quill-intro.mp4). The editable source lives here. A Mac with the Swift compiler, Node.js, FFmpeg with libx264, and `cwebp` for the poster can rebuild it from the checkout, once the music is saved as `video/assets/audio.mp3` (see [Render and export](#render-and-export)). No WordPress account, API key or previous chat is needed.

A future edit can start with a request like this.

> Read video/tour/README.md. Change the caption at 0:48 to “Pick a featured image.” Render a short preview, then rebuild the web cut with the same music. Leave the archived tour alone.

## Preview an edit

Run these commands from the repository root. The script writes only to the ignored `video/out/tour/` directory.

```sh
video/tour/render.sh stills 19.8,48.64,50.46
video/tour/render.sh clip 2820 240
open video/out/tour/preview.mp4
```

Stills take film times in seconds and go into `stills/`. Clips take a zero-based start frame and a frame count. Multiply seconds by 60. This example previews four seconds starting at 0:47, without sound.

## Find the scene

| Time | Render name | What to change |
| --- | --- | --- |
| 0:00–0:13 | `intro` | Opening, offline draft, photo drop. Edit `intro.js` and the opening lines in `scenes.html`. |
| 0:13–0:27.42 | `editor` | Block drag, paragraph selection and Claude’s Make Shorter menu. Edit `editor.js`. The shortened text is `sentence` in `intro.js`. |
| 0:27.42–0:41 | `review` | Claude’s evaluation and the writer’s last sentence. Edit `writeReview` and `finishLine` in `timeline.js`. |
| 0:41–0:54 | `publish` | WordPress save, categories, tags, featured image and Publish. See `featureStep`, `timelineKeys`, `finalKeys` in `timeline.js` and `picker.html`. |
| 0:54–1:10 | `site` | The Slow Miles post and download card. Edit `scenes.html` and `ending` in `timeline.js`. |

The tour’s captions and download requirements are in [scenes.html](scenes.html). [tour.css](tour.css) sets IBM Plex Sans Medium, the warm emphasis color, the post layout and the camera layers. The ridge photo appears in the editor, the Media Library, the featured image preview and below the published title. The campsite stays under “Camp at dusk” after the block move. Check both scenes after changing shared text or photos.

## Render and export

On a fresh checkout, build all five scenes once. Run the poster command when its text, image or window changes.

```sh
video/tour/render.sh all
video/tour/render.sh poster
```

For later edits, render just the scenes that changed, then export. This example replaces the publishing scene. The export uses the other four clips already in `out/tour/`. If they are missing or out of date, run `all`.

```sh
video/tour/render.sh publish
video/tour/render.sh export
open video/out/tour/quill-intro.mp4
```

The export joins 4,202 frames at 1920 × 1080 and 60 fps, then adds the music from `video/assets/audio.mp3` into `master.mp4`: stereo, 48 kHz, turned down 4.7 dB, as 256 kb/s AAC. The web copy uses H.264, CRF 28 (about 12 MB), a 180-frame keyframe interval and fast start. The track is [Smooth Jazz by atlasaudio](https://pixabay.com/music/smooth-jazz-smooth-jazz-589997/). It runs 70.03 seconds, the length of the tour, and its fade-out is part of the file. There is no narration or interface audio.

The MP3 is gitignored because the Pixabay license doesn't allow redistributing it on its own. Download it from that page and save it as `video/assets/audio.mp3`; `export` and `all` stop with a message if it's missing. If you change the music or length, update the audio input in `render.sh`, the beat grid, `window.DURATION`, the five frame ranges and the export frame check together.

## How the motion works

[build.mjs](build.mjs) assembles a temporary HTML stage from the shared [window](../index.html) and this folder’s scenes. Quill’s real editor runs in an iframe. The Mac window, pointer, Media Library, Claude responses and published page are staged locally. The shared stage also powers the original tour, product stills and live demo. Keep tour-only changes here.

- `window.capture(s)` in [timeline.js](timeline.js) takes film seconds. The beat grid starts at 0.079 seconds and runs at 90 BPM. `B(n, value)` places a keyframe on beat n. `firstMap` maps film time to the opening animation. `timelineKeys` drives the shared app controls and `finalKeys` drives the camera.
- The paragraph drag runs from 19.12 to 20.49 seconds. `posAtPoint` maps the pointer to a text position. Keep one diagonal drag, a pause through 20.85, then a return to the selection before the menu opens at 21.40.
- In layered shots the renderer snapshots the editor at a fixed scale and moves that image over a separate background. Scaling live WebKit text on every frame made it shake. A nonzero `freeze` reuses the app layer. Set it to zero during any added movement. Captions need a changing background cache key while they move.
- The poster has its own composition in `poster.js` and `poster.css`. The browser scrubber in `video/preview.html` plays the original timeline. Use the commands above to preview this tour.

## Replace or restore the website files

Review the selection at 0:19, the picker at 0:48 and the transition to the published post at 0:54. Check the final call to action and listen through the fade. After approval, copy the web cut and its poster to the existing paths.

```sh
cp video/out/tour/quill-intro.mp4 site/video/
cp video/out/tour/quill-intro-poster.webp site/video/
```

Check the homepage link, dialog title, `#tour-summary` and audio description in [site/index.html](../../site/index.html). Test the homepage link and `#tour` directly. The modal should open, show its poster, play and pause on close. Deployment is separate from editing the repo.

The original 68-second tour and its poster are archived in [video/archive/opus/](../archive/opus/README.md), outside the published directory. Its README has the steps to put it back on the site. A rollback doesn't affect later tour exports, which take their music from the MP3, not from `site/video/`.

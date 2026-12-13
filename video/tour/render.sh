#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out=out/tour
mkdir -p "$out"

build_renderer() {
  node tour/build.mjs "$@"
  for source in render/*.swift; do
    if [[ ! -x "$out/render" || "$source" -nt "$out/render" ]]; then
      swiftc -O render/*.swift -o "$out/render"
      break
    fi
  done
}

render_clip() {
  "$out/render" .. "$out/$1.mp4" --tour --fps 60 --bitrate 13500000 --start-frame "$2" --frames "$3"
}

render_scene() {
  case "$1" in
    intro)   render_clip intro 0 780 ;;
    editor)  render_clip editor 780 865 ;;
    review)  render_clip review 1645 815 ;;
    publish) render_clip publish 2460 780 ;;
    site)    render_clip site 3240 962 ;;
    *) echo "Choose intro, editor, review, publish, site, stills, poster, clip, export, or all." >&2; exit 2 ;;
  esac
}

music=assets/audio.mp3

check_music() {
  if [[ ! -f "$music" ]]; then
    echo "Missing video/$music. Download Smooth Jazz by atlasaudio from Pixabay and save it there (see video/README.md)." >&2
    exit 1
  fi
}

export_tour() {
  check_music
  printf "file '%s.mp4'\n" intro editor review publish site > "$out/parts.txt"
  ffmpeg -v error -y -f concat -safe 0 -i "$out/parts.txt" -c copy "$out/silent.mp4"
  frames=$(ffprobe -v error -select_streams v -show_entries stream=nb_frames -of csv=p=0 "$out/silent.mp4")
  if [[ "$frames" != 4202 ]]; then
    echo "Expected 4202 frames, found $frames. Check the scene lengths." >&2
    exit 1
  fi
  ffmpeg -v error -y -i "$out/silent.mp4" -i "$music" \
    -map 0:v:0 -map 1:a:0 -map_metadata -1 -c:v copy \
    -af volume=-4.7dB -ac 2 -ar 48000 -c:a aac -b:a 256k \
    -metadata title="Quill for Mac — No Wi-Fi Up Here" \
    -metadata comment="Full-length film · Music — Smooth Jazz by atlasaudio · https://pixabay.com/music/smooth-jazz-smooth-jazz-589997/" \
    -movflags +faststart "$out/master.mp4"
  ffmpeg -v error -y -i "$out/master.mp4" -c:v libx264 -preset medium -crf 28 -g 180 \
    -pix_fmt yuv420p -c:a copy -movflags +faststart "$out/quill-intro.mp4"
}

case "${1:-}" in
  stills)
    build_renderer
    "$out/render" .. "$out/check.mp4" --tour --stills "${2:-1.5,10,16,19.8,22,31,38,48.64,50.46,55.5,65}" --stills-dir "$out/stills"
    ;;
  poster)
    build_renderer poster
    "$out/render" .. "$out/check.mp4" --tour --stills 0 --stills-dir "$out/poster"
    cwebp -quiet -q 91 -resize 1920 1080 "$out/poster/t00.00.png" -o "$out/quill-intro-poster.webp"
    ;;
  clip)
    build_renderer
    render_clip preview "${2:?first frame}" "${3:?frame count}"
    ;;
  all)
    check_music
    build_renderer
    for scene in intro editor review publish site; do render_scene "$scene"; done
    export_tour
    ;;
  export) export_tour ;;
  *) build_renderer; render_scene "${1:-}" ;;
esac

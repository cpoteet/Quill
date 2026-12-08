"""Helpers for capturing Quill references (video/fidelity/capture.md).

  python3 frames.py stable <a.png> <b.png>          exit 0 if two captures differ by no more than a caret
  python3 frames.py pick <on|off> <out.png> <frames…> keep the frame whose caret is fully on or fully off

The caret is amber (the accent) and fades rather than switching off, so each frame is scored by how amber
the pixels that change between frames are (red minus blue). Needs Pillow (python3 without -I).
"""
import sys
from PIL import Image, ImageChops


def changed_box(images):
    changed = Image.new("L", images[0].size, 0)
    for img in images[1:]:
        changed = ImageChops.lighter(changed, ImageChops.difference(images[0], img).convert("L"))
    return changed.point(lambda v: 255 if v > 40 else 0).getbbox()


def stable(a, b):
    a, b = (Image.open(p).convert("RGB") for p in (a, b))
    if a.size != b.size:
        return False
    box = changed_box([a, b])
    return not box or (box[2] - box[0] <= 16 and box[3] - box[1] <= 120)


def pick(mode, out, frames):
    originals = [Image.open(f) for f in frames]  # saved untouched, so the corners' alpha survives
    images = [img.convert("RGB") for img in originals]
    box = changed_box(images)
    if not box:
        originals[0].save(out)
        print(f"nothing blinked across {len(frames)} frames; check by eye. Wrote {out}")
        return
    w, h = box[2] - box[0], box[3] - box[1]
    if w > 16 or h > 120:
        sys.exit(f"Something bigger than a caret changed between frames ({w}x{h}px at {box[:2]}): wait and capture again.")
    scores = [sum(max(0, r - b) for r, _, b in img.crop(box).getdata()) for img in images]
    best = (max if mode == "on" else min)(range(len(scores)), key=scores.__getitem__)
    originals[best].save(out)
    print(f"wrote {out}: frame {best + 1} of {len(frames)}, caret {mode} at {box[:2]}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["stable"] and len(args) == 3:
        sys.exit(0 if stable(*args[1:]) else 1)
    if args[:1] == ["pick"] and len(args) >= 4 and args[1] in ("on", "off"):
        pick(args[1], args[2], args[3:])
        sys.exit(0)
    sys.exit(__doc__)

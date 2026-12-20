"""A painted ground tile made to repeat without a seam (the plan's "ground with texture"): the picture
cross-faded with itself shifted by half, so the shifted copy's edges, which do meet, cover the original's,
which don't, and the original is kept in the middle. Used by the shape server (POST /tile) and tools/ground_try.py."""
import numpy
from PIL import Image


def seamless(tile: Image.Image) -> Image.Image:
    a = numpy.asarray(tile.convert("RGB"), dtype=numpy.float32)
    h, w = a.shape[:2]
    shifted = numpy.roll(a, (h // 2, w // 2), axis=(0, 1))
    ys = numpy.abs(numpy.linspace(-1.0, 1.0, h))[:, None]
    xs = numpy.abs(numpy.linspace(-1.0, 1.0, w))[None, :]
    keep = numpy.clip(1.0 - numpy.maximum(ys, xs), 0.0, 1.0)[:, :, None] ** 0.5  # 1 at the middle, 0 at the edges
    return Image.fromarray((a * keep + shifted * (1.0 - keep)).astype(numpy.uint8))


def make_tile(picture: str, out: str) -> dict:
    seamless(Image.open(picture)).save(out)
    return {"ok": True}

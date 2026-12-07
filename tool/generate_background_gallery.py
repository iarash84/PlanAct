"""Build four name-specific illustrations with texture from bundled originals.

Python standard library only. Uses a subtle source texture under new geometry, replaces
photographic revisions, and never modifies any of the three original files.
See assets/backgrounds/README.md for scope and provenance limitations.
"""

from pathlib import Path
import hashlib
import math
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1] / 'assets' / 'backgrounds'
# Shadow / lower midtone / upper midtone / paper highlight.
VARIANTS = {
    'misty-mountains.png': ('persian-waves.png',
        [(32, 65, 75), (83, 124, 132), (165, 190, 186), (237, 241, 229)]),
    'silk-dunes.png': ('persian-waves.png',
        [(85, 59, 58), (153, 111, 92), (210, 178, 139), (249, 235, 208)]),
    'indigo-garden.png': ('botanical-paper.png',
        [(35, 44, 80), (81, 96, 130), (153, 171, 190), (222, 230, 234)]),
    'quiet-dawn.png': ('night-waves.png',
        [(71, 66, 104), (133, 119, 152), (200, 169, 178), (249, 225, 209)]),
}


def paeth(a, b, c):
    p = a + b - c
    distances = (abs(p - a), abs(p - b), abs(p - c))
    return (a, b, c)[distances.index(min(distances))]


def read_png(path):
    data = path.read_bytes()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('Not a PNG')
    width, height, depth, kind, compression, filtering, interlace = struct.unpack(
        '>IIBBBBB', data[16:29])
    if (depth, kind, compression, filtering, interlace) != (8, 2, 0, 0, 0):
        raise ValueError('Expected non-interlaced RGB8 original')
    compressed = bytearray()
    offset = 8
    while offset < len(data):
        size = struct.unpack('>I', data[offset:offset + 4])[0]
        payload = data[offset + 8:offset + 8 + size]
        tag = data[offset + 4:offset + 8]
        crc = struct.unpack('>I', data[offset + 8 + size:offset + 12 + size])[0]
        if zlib.crc32(tag + payload) != crc:
            raise ValueError('Corrupt source PNG')
        if tag == b'IDAT':
            compressed.extend(payload)
        offset += size + 12
    raw = zlib.decompress(compressed)
    stride = width * 3
    if len(raw) != (stride + 1) * height:
        raise ValueError('Unexpected source data length')
    pixels = bytearray()
    previous = bytearray(stride)
    for row in range(height):
        start = row * (stride + 1)
        method = raw[start]
        current = bytearray(raw[start + 1:start + stride + 1])
        for i in range(stride):
            left = current[i - 3] if i >= 3 else 0
            above = previous[i]
            corner = previous[i - 3] if i >= 3 else 0
            predictors = (0, left, above, (left + above) // 2)
            if method == 4:
                prediction = paeth(left, above, corner)
            elif method < 4:
                prediction = predictors[method]
            else:
                raise ValueError('Unknown PNG filter')
            current[i] = (current[i] + prediction) & 255
        pixels.extend(current)
        previous = current
    return width, height, pixels


def recolor(pixels, palette):
    # Percentile anchors make all palettes usable for both pale and dark sources.
    lumas = [round(.2126 * pixels[i] + .7152 * pixels[i + 1] +
                   .0722 * pixels[i + 2]) for i in range(0, len(pixels), 3)]
    ordered = sorted(lumas)
    low = ordered[len(ordered) // 100]
    high = ordered[len(ordered) * 99 // 100]
    output = bytearray(len(pixels))
    for index, luma in enumerate(lumas):
        t = max(0, min(1, (luma - low) / max(1, high - low))) * 3
        segment = min(2, int(t))
        fraction = t - segment
        for channel in range(3):
            base = palette[segment][channel]
            end = palette[segment + 1][channel]
            # Keep fine original color variations without oversaturating accents.
            detail = (pixels[index * 3 + channel] - luma) * .10
            output[index * 3 + channel] = max(0, min(255, round(
                base + (end - base) * fraction + detail)))
    return output


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(v + (w - v) * t for v, w in zip(a, b))


def smooth(edge, y, width=.003):
    t = max(0.0, min(1.0, (y - edge) / width + .5))
    return t * t * (3 - 2 * t)


def mountain(x, y):
    color = mix((230, 235, 222), (144, 178, 176), y)
    for i, tone in enumerate([(179, 199, 193), (137, 172, 173),
                              (92, 139, 148), (54, 105, 121)]):
        # Distinct angular peaks rather than the source's flowing wave contours.
        phase = x * (3.4 + i * .35) + i * .63
        triangle = abs((phase % 2) - 1)
        edge = .35 + i * .16 + .14 * triangle + .018 * math.sin(x * 29 + i)
        color = mix(color, tone, smooth(edge, y))
        fold = math.exp(-((y - edge - .035) / .025) ** 2)
        color = mix(color, (190, 210, 199), fold * .16)
        depth = y - edge
        if 0 < depth < .19:
            # Broken contour engraving, not photographic rock texture.
            contour = depth * 155 + .75 * math.sin(x * 18 + i)
            stroke = max(0, math.cos(contour)) ** 24
            fade = math.sin(math.pi * depth / .19) * (.5 + .5 * math.sin(x * 13 + i) ** 2)
            color = mix(color, (193, 212, 202), stroke * fade * .20)
            seam = max(0, math.cos(x * 49 + depth * 29 + i * 2)) ** 30
            color = mix(color, tone, seam * fade * .12)
    ribbon = math.exp(-((y - .51 - .018 * math.sin(x * 8)) / .012) ** 2)
    color = mix(color, (226, 232, 217), ribbon * .18)
    mist = math.exp(-((y - .64 - .024 * math.sin(x * 6)) / .065) ** 2)
    return mix(color, (226, 232, 217), mist * .48)


def dunes(x, y):
    color = mix((247, 234, 207), (202, 164, 129), y)
    for i, tone in enumerate([(223, 195, 154), (204, 164, 124),
                              (181, 133, 104), (144, 102, 90)]):
        edge = .39 + i * .165 + .115 * math.sin(x * 3.8 + i * 1.8)
        inside = smooth(edge, y)
        color = mix(color, tone, inside)
        rim = math.exp(-((y - edge - .006) / .007) ** 2)
        color = mix(color, (250, 228, 185), rim * .55)
        # Fine engraved sand contours, bounded to each dune's upper slope.
        depth = y - edge
        if 0 < depth < .14:
            drift = .65 * math.sin(x * 19 + depth * 33 + i)
            line = max(0, math.cos(depth * 680 + x * 8 + drift + i)) ** 16
            color = mix(color, (245, 220, 179), line * .14 * (1 - depth / .14))
            secondary = max(0, math.cos(depth * 236 + x * 13 + drift)) ** 28
            taper = math.sin(math.pi * depth / .14)
            color = mix(color, (244, 215, 174), secondary * taper * .16)
            shadow = max(0, math.cos(depth * 236 + x * 13 + drift + .45)) ** 20
            color = mix(color, (151, 110, 91), shadow * taper * .07)
    return color


def foliage(x, y):
    color = mix((218, 227, 231), (123, 143, 169), y)
    for side in (0, 1):
        for branch in range(2):
            base = .035 + branch * .11
            stem_x = base + .045 * math.sin(y * 6 + branch)
            if side:
                stem_x = 1 - stem_x
            distance = abs(x - stem_x)
            color = mix(color, (65, 81, 115),
                        math.exp(-(distance / .0018) ** 2) * .55)
            # Small paired buds stay at the margins, away from the quiet center.
            bud_y = .075 + branch * .055
            bud_x = base + .045 * math.sin(bud_y * 6 + branch)
            if side:
                bud_x = 1 - bud_x
            bud = ((x - bud_x) / .008) ** 2 + ((y - bud_y) / .012) ** 2
            color = mix(color, (164, 175, 193), (1 - smooth(1, bud, .3)) * .65)
            for i in range(6):
                cy = .12 + i * .155 + branch * .055
                cx = base + .045 * math.sin(cy * 6 + branch)
                sign = 1 if i % 2 == 0 else -1
                if side:
                    cx = 1 - cx
                    sign = -sign
                dx, dy = x - cx, (y - cy) * 1.777
                u = dx * sign * .78 - dy * .626
                v = dx * sign * .626 + dy * .78
                if 0 < u < .20:
                    half = .038 * math.sin(math.pi * u / .20)
                    alpha = smooth(abs(v), half, .003) * .70
                    tone = (73 + branch * 22, 89 + branch * 23, 126 + branch * 22)
                    color = mix(color, tone, alpha)
                    vein = math.exp(-(v / .0012) ** 2) * alpha
                    color = mix(color, (179, 190, 204), vein * .40)
                    if abs(v) < half:
                        # Alternating oblique side veins with soft tapered tips.
                        vein_phase = (u - abs(v) * .85) * 190
                        side_vein = max(0, math.cos(vein_phase)) ** 24
                        taper = math.sin(math.pi * u / .20) * (1 - abs(v) / half)
                        color = mix(color, (179, 190, 204), side_vein * taper * alpha * .26)
                        edge_light = math.exp(-((abs(v) - half * .84) / .0018) ** 2)
                        color = mix(color, (157, 174, 193), edge_light * alpha * .20)
    return color


def sunrise(x, y):
    color = mix((132, 123, 160), (245, 207, 183), min(1, y / .68))
    distance = math.sqrt(((x - .68) * .5625) ** 2 + (y - .39) ** 2)
    color = mix(color, (255, 233, 202), math.exp(-(distance / .19) ** 2) * .65)
    color = mix(color, (255, 239, 209), (1 - smooth(.052, distance, .004)) * .78)
    cloud = math.exp(-((y - .31 - .013 * math.sin(x * 5)) / .007) ** 2)
    color = mix(color, (234, 204, 200), cloud * .34)
    for band in range(3):
        height = .19 + band * .115 + .012 * math.sin(x * (7 + band) + band)
        ribbon = math.exp(-((y - height) / (.004 + band * .002)) ** 2)
        broken = .35 + .65 * math.sin(x * 4 + band * 1.8) ** 2
        color = mix(color, (233, 206, 204), ribbon * broken * .20)
    horizon = math.exp(-((y - .64 - .008 * math.sin(x * 9)) / .018) ** 2)
    color = mix(color, (250, 222, 196), horizon * .25)
    for i, tone in enumerate([(174, 154, 177), (133, 131, 160), (94, 109, 139)]):
        edge = .68 + i * .12 + .037 * math.sin(x * 5.2 + i * 1.7)
        color = mix(color, tone, smooth(edge, y, .009))
        depth = y - edge
        if 0 < depth < .065:
            line = max(0, math.cos(depth * 320 + .5 * math.sin(x * 12 + i))) ** 24
            color = mix(color, (214, 188, 193), line * (1 - depth / .065) * .13)
    return color


PAINTERS = [mountain, dunes, foliage, sunrise]


def illustrate(width, height, source, painter):
    output = bytearray(len(source))
    for row in range(height):
        y = row / (height - 1)
        for col in range(width):
            x = col / (width - 1)
            offset = (row * width + col) * 3
            # New geometry dominates; small source contribution preserves paper richness.
            color = mix(painter(x, y), source[offset:offset + 3], .07)
            grain = (((col * 73 + row * 151) % 19) - 9) * .12
            for channel in range(3):
                output[offset + channel] = max(0, min(255, round(color[channel] + grain)))
    return output


def encode_png(width, height, pixels):
    stride = width * 3
    raw = bytearray()
    for row in range(height):
        raw.append(1)  # Sub filter compresses the original fine texture efficiently.
        start = row * stride
        for col in range(stride):
            value = pixels[start + col]
            left = pixels[start + col - 3] if col >= 3 else 0
            raw.append((value - left) & 255)

    def chunk(tag, payload):
        return (struct.pack('>I', len(payload)) + tag + payload +
                struct.pack('>I', zlib.crc32(tag + payload)))

    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack(
        '>IIBBBBB', width, height, 8, 2, 0, 0, 0)) +
        chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


def main():
    sources = {}
    staged = {}
    for painter, (target, (source, palette)) in zip(PAINTERS, VARIANTS.items()):
        if source not in sources:
            sources[source] = read_png(ROOT / source)
        width, height, pixels = sources[source]
        toned = recolor(pixels, palette)
        data = encode_png(width, height, illustrate(width, height, toned, painter))
        staged[target] = data
        print(target, f'{width}x{height}', len(data),
              hashlib.sha256(data).hexdigest(), flush=True)
    for target, data in staged.items():
        (ROOT / target).write_bytes(data)


if __name__ == '__main__':
    main()

from pathlib import Path
import hashlib
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
REFERENCE = "DeltaLS_rafaga_803"

def make_plan(session, capture, output):
    info = capture / f"{REFERENCE}.txt"
    saved = output / info.name
    shutil.copyfile(info, saved)
    short = session / "capture"
    short.symlink_to(capture, target_is_directory=True)
    constants = next(x.split()[2:] for x in info.read_text().splitlines() if x.startswith("constants 1 "))
    assert len(constants) == 16 and constants[10:14] == ["fffffbbf", "00000002", "00000001", "000027f7"]
    with (output / "SHA256_rafaga_803.txt").open("w") as checksums:
        for item in [info, *sorted(capture.glob(f"{REFERENCE}_*.raw"))]:
            with item.open("rb") as source:
                print(hashlib.file_digest(source, "sha256").hexdigest(), item.name, file=checksums)
    real_groups = ((1, 0, 2, 3), (5, 4, 6, 7), (10, 9, 11, 12),
                   (15, 14, 16, 17), (20, 19, 21, 22))
    plan = session / "plan.txt"
    with plan.open("w") as file:
        print("2560 1440 1506 847", " ".join(constants), len(real_groups), sep="\n", file=file)
        for group in real_groups:
            print(*(short / f"{REFERENCE}_{index:02}.raw" for index in group), file=file)
    return plan

def raw(path, box):
    x0, y0, x1, y1 = box
    words = np.memmap(path, "<u4", mode="r", shape=(1440, 2560))[y0:y1, x0:x1]
    return np.stack([(words >> shift) & 1023 for shift in (0, 10, 20)], axis=-1).astype(np.float32)

def draw_panels(rows, dest, scale):
    boxes = rows[0][1][0][1]
    h, w = boxes.shape[:2]
    cols = len(rows[0][1])
    title_space = 57
    panel_height = h * scale + title_space + 10
    margin = 8
    canvas = Image.new("RGB", (cols * (w*scale + margin) + margin, len(rows)*panel_height), "#12181f")
    draw = ImageDraw.Draw(canvas)
    large = ImageFont.load_default(size=19)
    small = ImageFont.load_default(size=16)
    for row, (heading, panels) in enumerate(rows):
        y = row * panel_height
        draw.text((margin, y+5), heading, fill="white", font=large)
        for column, (label, view) in enumerate(panels):
            x = margin + column * (w*scale+margin)
            display = np.round(view * (255/1023)).astype(np.uint8)
            img = Image.fromarray(display)
            if scale != 1:
                img = img.resize((w*scale,h*scale), Image.Resampling.NEAREST)
            draw.text((x, y+31), label, fill="#d9e1e8", font=small)
            canvas.paste(img, (x, y+title_space))
    canvas.save(dest)

def gradient_error(image, reference, mask):
    err = np.mean(image-reference, axis=2)
    dx = gaussian_filter(err, sigma=2.5, order=(0,1))
    dy = gaussian_filter(err, sigma=2.5, order=(1,0))
    return np.sqrt(np.mean((dx**2+dy**2)[mask]))

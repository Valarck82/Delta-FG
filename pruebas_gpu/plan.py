"""Prepara para medir.cpp un plan a partir del manifiesto RAW de DeltaFG."""
from collections import defaultdict
from pathlib import Path
from struct import pack, unpack
import sys

def from_word(word):
    return unpack("<f", pack("<I", int(word, 16)))[0]

def main(manifest, limit):
    texts = manifest.read_text().splitlines()
    frames = defaultdict(dict)
    for line in texts:
        if line.startswith("slot "):
            info = dict(item.split("=", 1) for item in line.split()[2:])
            frames[int(info["pair"])][info["kind"]] = info
    sizes = [first["size"] for first in (frames[0]["real_hud"], frames[0]["movimiento"], frames[0]["profundidad"])]
    (w, h), (mw, mh), (zw, zh) = [tuple(map(int, size.split("x"))) for size in sizes]
    words = next(line for line in texts if line.startswith("constants 1 ")).split()[2:]
    if words[9] != "00000001" or words[11] != "00000002" or words[-1] != "00001100":
        raise ValueError("El banco usa profundidad invertida, color RGB10 PQ y 2×")
    print(w, h, mw, mh, zw, zh, round(zw * from_word(words[6])), round(zh * from_word(words[7])),
          mw * from_word(words[2]), mh * from_word(words[3]), min(limit, len(frames)))
    for index in sorted(frames)[:limit]:
        for kind in ("real_hud", "real", "movimiento", "profundidad"):
            raw = manifest.parent / frames[index][kind]["file"]
            if not raw.is_file():
                raise FileNotFoundError(raw)
            print("Z:" + str(raw.resolve()))

if __name__ == "__main__":
    main(Path(sys.argv[1]), int(sys.argv[2]))

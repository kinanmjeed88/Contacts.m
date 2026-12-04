#!/usr/bin/env python3
"""
أداة تحليل النماذج الأصلية واستخراج الأصول الرسومية (قابلة لإعادة التشغيل).
- لا تعدّل أو تحذف أي ملف أصلي في جذر المستودع.
- تحسب البصمات (MD5/SHA256/pHash) وتكشف التكرارات الدقيقة والبصرية.
- تقيس الخطوط الفاصلة والإطارات من البكسلات فعلياً.
- تنسخ الأصول الأصلية الفريدة إلى public/assets/originals وتستخرج الشعارات والأختام النظيفة.
"""
from __future__ import annotations
import hashlib
import json
import shutil
from pathlib import Path
import cv2
import imagehash
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PUBLIC_ASSETS = ROOT / "public" / "assets"

# (asset_id, source_file, normalized box x0,y0,x1,y1, category, arabic_label, remove_bg_mode)
CROPS = [
    ("iraq-eagle-color", "IMG_20261204_141856_186.jpg", (0.430, 0.048, 0.572, 0.138), "logo", "شعار جمهورية العراق (ملون)", "flood"),
    ("iraq-eagle-color-school", "IMG_20261204_141856_128.jpg", (0.440, 0.100, 0.555, 0.180), "logo", "شعار الجمهورية (تربية - ملون)", "flood"),
    ("iraq-eagle-bw", "IMG_20261204_141856_245.jpg", (0.437, 0.072, 0.564, 0.174), "logo", "شعار جمهورية العراق (أحادي عالي الدقة)", "flood"),
    ("parliament-logo", "IMG_20261204_141836_194.jpg", (0.395, 0.042, 0.605, 0.172), "logo", "شعار مجلس النواب العراقي", "flood"),
    ("siic-logo", "IMG_20261204_141836_299.jpg", (0.395, 0.048, 0.555, 0.168), "logo", "شعار المجلس الإسلامي العراقي الأعلى", "flood"),
    ("maysan-gov-logo", "IMG_20261204_141851_060.jpg", (0.425, 0.032, 0.565, 0.168), "logo", "شعار محافظة ميسان (ملون)", "flood"),
    ("maysan-hr-logo", "IMG_20261204_141850_271.jpg", (0.395, 0.092, 0.498, 0.186), "logo", "شعار ديوان محافظة ميسان (موارد بشرية)", "flood"),
    ("basra-gov-gold", "IMG_20261204_141850_311.jpg", (0.415, 0.035, 0.555, 0.112), "logo", "شعار محافظة البصرة (ذهبي)", "none"),
    ("basra-gov-bw", "IMG_20261204_141855_628.jpg", (0.395, 0.032, 0.595, 0.142), "logo", "شعار محافظة البصرة (مكتب المحافظ)", "flood"),
    ("anbar-edu-logo", "IMG_20261204_141850_956.jpg", (0.140, 0.038, 0.286, 0.134), "logo", "شعار تربية الأنبار", "circle"),
    ("moe-round-seal", "IMG_20261204_141856_128.jpg", (0.778, 0.115, 0.872, 0.172), "logo", "شعار وزارة التربية الدائري", "flood"),
    ("pmo-oval-stamp", "IMG_20261204_141850_428.jpg", (0.165, 0.460, 0.455, 0.550), "stamp", "ختم مكتب رئيس مجلس الوزراء (مرجعي)", "ink_blue"),
    ("siic-red-stamp", "IMG_20261204_141836_299.jpg", (0.085, 0.565, 0.280, 0.690), "stamp", "ختم دائري أحمر (مرجعي)", "red"),
    ("maysan-round-stamp", "IMG_20261204_141851_060.jpg", (0.465, 0.655, 0.630, 0.755), "stamp", "ختم محافظة ميسان الدائري (مرجعي)", "red"),
    ("anbar-corner-tl", "IMG_20261204_141850_956.jpg", (0.000, 0.000, 0.136, 0.060), "pattern", "الزاوية العلوية اليسرى (تربية الأنبار)", "none"),
    ("anbar-top-pattern", "IMG_20261204_141850_956.jpg", (0.295, 0.000, 1.000, 0.038), "pattern", "الشريط الزخرفي العلوي الأيمن (تربية الأنبار)", "none"),
    ("anbar-corner-br", "IMG_20261204_141850_956.jpg", (0.835, 0.895, 1.000, 1.000), "pattern", "الزاوية السفلية اليمنى (تربية الأنبار)", "none"),
]


def group_indices(idxs: np.ndarray, gap: int = 4) -> list[list[int]]:
    if len(idxs) == 0:
        return []
    groups = [[int(idxs[0])]]
    for x in idxs[1:]:
        x = int(x)
        if x - groups[-1][-1] <= gap:
            groups[-1].append(x)
        else:
            groups.append([x])
    return groups


def measure_geometry(path: Path) -> dict:
    img = cv2.imread(str(path))
    h, w = img.shape[:2]
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    bw = cv2.adaptiveThreshold(gray, 255, cv2.ADAPTIVE_THRESH_MEAN_C, cv2.THRESH_BINARY_INV, 25, 12)
    horiz = cv2.morphologyEx(bw, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_RECT, (max(30, w // 4), 1)))
    vert = cv2.morphologyEx(bw, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_RECT, (1, max(30, h // 4))))
    h_groups = group_indices(np.where(horiz.sum(axis=1) > 255 * w * 0.45)[0])
    v_groups = group_indices(np.where(vert.sum(axis=0) > 255 * h * 0.45)[0])
    hy = [round(float(np.mean(g)) / h, 4) for g in h_groups]
    vx = [round(float(np.mean(g)) / w, 4) for g in v_groups]
    bright = gray >= np.percentile(gray, 70)
    bg_bgr = np.median(img[bright], axis=0) if bright.any() else np.array([255, 255, 255])
    bg_hex = "#%02x%02x%02x" % tuple(int(v) for v in (bg_bgr[2], bg_bgr[1], bg_bgr[0]))
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    sat_ratio = round(float(np.mean(hsv[:, :, 1] > 60)), 4)
    header_sep = next((y for y in hy if 0.12 <= y <= 0.32), None)
    return {
        "width": w,
        "height": h,
        "aspectRatio": round(w / h, 4),
        "a4Deviation": round(abs(w / h - 210 / 297), 4),
        "horizontalLinesY": hy,
        "verticalLinesX": vx,
        "headerSeparatorY": header_sep,
        "paperColorHex": bg_hex,
        "coloredPixelRatio": sat_ratio,
        "isGrayscaleScan": sat_ratio < 0.005,
    }


def remove_paper_background(rgba: np.ndarray, mode: str) -> np.ndarray:
    if mode == "none":
        return rgba
    rgb = rgba[:, :, :3]
    if mode == "circle":
        h, w = rgb.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        nx = (xx - w * 0.5) / (w * 0.48)
        ny = (yy - h * 0.52) / (h * 0.48)
        dist = np.sqrt(nx * nx + ny * ny)
        rgba[:, :, 3] = (np.clip((1.02 - dist) / 0.06, 0, 1) * 255).astype(np.uint8)
        return rgba
    if mode == "flood":
        # Pixels close to corner paper color, flood-filled from image borders only
        corners = np.concatenate([rgb[:3, :3].reshape(-1, 3), rgb[:3, -3:].reshape(-1, 3),
                                  rgb[-3:, :3].reshape(-1, 3), rgb[-3:, -3:].reshape(-1, 3)])
        bg = np.median(corners, axis=0)
        dist = np.linalg.norm(rgb.astype(np.float32) - bg.astype(np.float32), axis=2)
        candidate = (dist < 38).astype(np.uint8)
        h, w = candidate.shape
        mask = np.zeros((h + 2, w + 2), np.uint8)
        flooded = candidate.copy()
        for seed in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
            if candidate[seed[1], seed[0]] == 1:
                cv2.floodFill(flooded, mask, seed, 2)
        alpha = np.where(flooded == 2, 0, 255).astype(np.uint8)
        # Feather edge slightly for smoother compositing
        soft = np.clip((dist - 20) / 25.0, 0, 1) * 255
        alpha = np.where(flooded == 2, np.minimum(alpha, soft).astype(np.uint8), alpha)
        rgba[:, :, 3] = alpha
        return rgba
    if mode == "ink_blue":
        lum = rgb.astype(np.float32).mean(axis=2)
        corners_lum = np.concatenate([lum[:4, :4].ravel(), lum[:4, -4:].ravel(), lum[-4:, -4:].ravel()])
        paper_lum = float(np.percentile(corners_lum, 85))
        strength = np.clip((paper_lum - lum - 20.0) / 34.0, 0, 1)
        target = np.array([45.0, 68.0, 120.0])
        for c in range(3):
            rgba[:, :, c] = np.clip(target[c] + (1.0 - strength) * 0, 0, 255).astype(np.uint8)
        rgba[:, :, 3] = (strength * 235).astype(np.uint8)
        return rgba
    if mode in ("blue", "red"):
        # Chromatic separation: isolate colored stamp ink while rejecting neutral black/gray printed text.
        r = rgb[:, :, 0].astype(np.float32)
        g = rgb[:, :, 1].astype(np.float32)
        b = rgb[:, :, 2].astype(np.float32)
        paper_patch = np.concatenate([rgb[:4, :4].reshape(-1, 3), rgb[:4, -4:].reshape(-1, 3),
                                      rgb[-4:, :4].reshape(-1, 3), rgb[-4:, -4:].reshape(-1, 3)]).astype(np.float32)
        if mode == "blue":
            raw_chroma = b - (r + g) / 2.0
            paper_chroma = float(np.median(paper_patch[:, 2] - (paper_patch[:, 0] + paper_patch[:, 1]) / 2.0))
            chroma = raw_chroma - paper_chroma
            strength = np.clip((chroma - 3.0) / 14.0, 0, 1)
            target = np.array([40.0, 70.0, 150.0])
        else:
            raw_chroma = r - (g + b) / 2.0
            paper_chroma = float(np.median(paper_patch[:, 0] - (paper_patch[:, 1] + paper_patch[:, 2]) / 2.0))
            chroma = raw_chroma - paper_chroma
            strength = np.clip((chroma - 6.0) / 22.0, 0, 1)
            target = np.array([190.0, 35.0, 50.0])
        # Un-premultiply approximate ink color against white paper for clean compositing on white pages
        safe = np.maximum(strength, 0.12)[:, :, None]
        paper = np.median(np.concatenate([rgb[:3, :3].reshape(-1, 3), rgb[-3:, -3:].reshape(-1, 3)]), axis=0)
        unmixed = paper[None, None, :] - (paper[None, None, :] - rgb.astype(np.float32)) / safe
        blended = 0.65 * unmixed + 0.35 * target[None, None, :]
        rgba[:, :, :3] = np.clip(blended, 0, 255).astype(np.uint8)
        rgba[:, :, 3] = (strength * 255).astype(np.uint8)
        return rgba
    return rgba


def main() -> None:
    for sub in ("originals", "logos", "stamps", "patterns"):
        (PUBLIC_ASSETS / sub).mkdir(parents=True, exist_ok=True)
    (ROOT / "docs").mkdir(exist_ok=True)
    (ROOT / "src" / "assets").mkdir(parents=True, exist_ok=True)

    files = sorted(p for p in ROOT.glob("*.jpg") if p.is_file())
    records = []
    seen_md5: dict[str, str] = {}
    unique_records = []
    phashes: dict[str, imagehash.ImageHash] = {}

    for f in files:
        raw = f.read_bytes()
        md5 = hashlib.md5(raw).hexdigest()
        sha256 = hashlib.sha256(raw).hexdigest()
        pil = Image.open(f)
        ph = imagehash.phash(pil, hash_size=16)
        phashes[f.name] = ph
        duplicate_of = seen_md5.get(md5)
        if not duplicate_of:
            seen_md5[md5] = f.name
        geo = measure_geometry(f)
        rec = {
            "file": f.name,
            "bytes": len(raw),
            "md5": md5,
            "sha256": sha256,
            "phash256": str(ph),
            "exactDuplicateOf": duplicate_of,
            **geo,
        }
        records.append(rec)
        if not duplicate_of:
            unique_records.append(rec)
            shutil.copy2(f, PUBLIC_ASSETS / "originals" / f.name)

    similar_pairs = []
    for i, a in enumerate(unique_records):
        for b in unique_records[i + 1:]:
            dist = phashes[a["file"]] - phashes[b["file"]]
            if dist <= 45:
                similar_pairs.append({"a": a["file"], "b": b["file"], "phash256Distance": int(dist)})

    manifest_assets = []
    for asset_id, src, box, category, label, mode in CROPS:
        im = Image.open(ROOT / src).convert("RGBA")
        w, h = im.size
        crop = im.crop((round(box[0] * w), round(box[1] * h), round(box[2] * w), round(box[3] * h)))
        if asset_id == "iraq-eagle-bw":
            # Erase the faint horizontal scan line passing behind the eagle neck (y ~ 0.138 of page)
            arr = np.array(crop)
            line_y = int((0.1385 - box[1]) * h)
            if 1 <= line_y < arr.shape[0] - 1:
                # Only clear near-uniform gray line pixels far from dark eagle ink
                for yy in range(line_y - 1, line_y + 2):
                    row = arr[yy, :, :3].astype(np.int16)
                    spread = row.max(axis=1) - row.min(axis=1)
                    mid = (row.mean(axis=1) > 175) & (row.mean(axis=1) < 245) & (spread < 30)
                    arr[yy, mid, :3] = [252, 250, 247]
                crop = Image.fromarray(arr)
        arr = remove_paper_background(np.array(crop), mode)
        if mode in ("flood", "red", "blue", "ink_blue"):
            # Feather outer crop edges (6%) so watermark/stamp crops never show rectangular seams on white paper
            hh, ww = arr.shape[:2]
            yy, xx = np.mgrid[0:hh, 0:ww]
            margin = np.minimum(np.minimum(xx, ww - 1 - xx) / max(1.0, ww * 0.07),
                                np.minimum(yy, hh - 1 - yy) / max(1.0, hh * 0.07))
            feather = np.clip(margin, 0, 1)
            arr[:, :, 3] = (arr[:, :, 3].astype(np.float32) * feather).astype(np.uint8)
        out_sub = "logos" if category == "logo" else ("stamps" if category == "stamp" else "patterns")
        out_rel = f"assets/{out_sub}/{asset_id}.png"
        Image.fromarray(arr).save(PUBLIC_ASSETS / out_sub / f"{asset_id}.png", optimize=True)
        manifest_assets.append({
            "id": asset_id,
            "label": label,
            "category": category,
            "url": out_rel,
            "widthPx": crop.width,
            "heightPx": crop.height,
            "sourceFile": src,
            "sourceBoxNormalized": box,
        })
        if asset_id in ("anbar-corner-br", "anbar-corner-tl", "anbar-top-pattern"):
            mirrored = Image.fromarray(arr).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            mirror_id = {"anbar-corner-br": "anbar-corner-bl", "anbar-corner-tl": "anbar-corner-tr",
                         "anbar-top-pattern": "anbar-top-pattern-left"}[asset_id]
            mirror_rel = f"assets/patterns/{mirror_id}.png"
            mirrored.save(PUBLIC_ASSETS / "patterns" / f"{mirror_id}.png", optimize=True)
            manifest_assets.append({
                "id": mirror_id,
                "label": label + " (معكوسة)",
                "category": "pattern",
                "url": mirror_rel,
                "widthPx": crop.width,
                "heightPx": crop.height,
                "sourceFile": src,
                "sourceBoxNormalized": box,
            })

    report = {
        "totalFiles": len(records),
        "uniqueFiles": len(unique_records),
        "exactDuplicates": [r for r in records if r["exactDuplicateOf"]],
        "visuallySimilarPairs": similar_pairs,
        "files": records,
        "extractedAssets": manifest_assets,
    }
    (ROOT / "docs" / "analysis_data.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    (ROOT / "src" / "assets" / "generatedManifest.json").write_text(
        json.dumps({"originals": unique_records, "duplicates": report["exactDuplicates"],
                    "similarPairs": similar_pairs, "assets": manifest_assets}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"Analyzed {len(records)} files ({len(unique_records)} unique); extracted {len(manifest_assets)} assets.")


if __name__ == "__main__":
    main()

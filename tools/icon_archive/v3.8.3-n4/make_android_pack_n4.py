# -*- coding: utf-8 -*-
"""N4 日记本 → Android 全套图标资源（5 档 mipmap / 圆形 / 自适应前景+背景）+ 替换进工程 res。"""
import os, shutil
import numpy as np
from PIL import Image, ImageDraw

BASE = r"C:\Users\LXD10\Desktop\心光APP\design\新图标方案"
RAW = os.path.join(BASE, "raw2", "N4_日记本.png")
MASTER = os.path.join(BASE, "候选母版2", "N4_日记本.png")
OUT = r"C:\Users\LXD10\Desktop\心光APP\design\android-icons-n4"
RES = r"D:\Dev\xinguang_app\android\app\src\main\res"
BACKUP = os.path.join(BASE, "backup-res-旧图标")

SIZE = 1024
CROP_PCT = 0.05


def rounded_mask(size, ratio):
    k = 4
    m = Image.new("L", (size * k, size * k), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size * k - 1, size * k - 1), radius=int(size * ratio * k), fill=255)
    return m.resize((size, size), Image.LANCZOS)


def circle_mask(size):
    k = 4
    m = Image.new("L", (size * k, size * k), 0)
    ImageDraw.Draw(m).ellipse((0, 0, size * k - 1, size * k - 1), fill=255)
    return m.resize((size, size), Image.LANCZOS)


os.makedirs(os.path.join(OUT, "drawable"), exist_ok=True)

# ---------- 1) 自适应分层 ----------
raw = Image.open(RAW).convert("RGB")
W, H = raw.size
m = int(W * CROP_PCT)
raw = raw.crop((m, m, W - m, H - m))
W2, H2 = raw.size
arr = np.asarray(raw).astype(np.float32)
L = arr.mean(axis=2)

# 背景：逐行取暗像素（绿底）中位数 → 竖向渐变
bg_rows = np.zeros((H2, 3), dtype=np.float32)
for y in range(H2):
    dark = arr[y][L[y] < 90]
    bg_rows[y] = np.median(dark, axis=0) if len(dark) else bg_rows[y - 1]
k = 31
kernel = np.ones(k) / k
for c in range(3):
    bg_rows[:, c] = np.convolve(np.pad(bg_rows[:, c], k // 2, mode="edge"), kernel, mode="valid")
bg_full = np.repeat(bg_rows[:, None, :], W2, axis=1)
bg_layer = Image.fromarray(np.clip(bg_full, 0, 255).astype(np.uint8)).resize((432, 432), Image.LANCZOS)
bg_layer.save(os.path.join(OUT, "drawable", "ic_launcher_background.png"))

# 前景：与背景色的距离做软抠像（本子、金星星、书签、软阴影都保留）
dist = np.sqrt(((arr - bg_rows[:, None, :]) ** 2).sum(axis=-1))
t = np.clip((dist - 9.0) / 30.0, 0.0, 1.0)
alpha = t * t * (3 - 2 * t)
# 清理背景晕影噪点：只保留以本子为中心、含软阴影的圆形区域
core = alpha > 0.55
ys, xs = np.nonzero(core)
cx, cy = (xs.min() + xs.max()) / 2.0, (ys.min() + ys.max()) / 2.0
yy, xx = np.mgrid[0:H2, 0:W2]
rr = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
R = rr[core].max() + 16.0
zone = np.clip((R + 10 - rr) / 10.0, 0.0, 1.0)
alpha *= zone
# 反预乘：去背景色溢出，半透明边缘还原物体本色
a3 = alpha[..., None]
fg_rgb = np.where(a3 > 0.02, bg_rows[:, None, :] + (arr - bg_rows[:, None, :]) / np.maximum(a3, 0.02), arr)
fg_rgb = np.clip(fg_rgb, 0, 255)
fg = np.dstack([fg_rgb, alpha * 255.0]).astype(np.uint8)
fg_img = Image.fromarray(fg, "RGBA").resize((432, 432), Image.LANCZOS)
# 自适应安全区：内容缩至 432 的 ~66%，保证 72dp 圆形/方圆遮罩不裁切主角
S_SCALE = 0.66
inner = fg_img.resize((int(432 * S_SCALE), int(432 * S_SCALE)), Image.LANCZOS)
fg_img = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
off = (432 - inner.size[0]) // 2
fg_img.paste(inner, (off, off))
fg_img.save(os.path.join(OUT, "drawable", "ic_launcher_foreground.png"))

comp = bg_layer.convert("RGBA"); comp.alpha_composite(fg_img)
ref = raw.resize((432, 432), Image.LANCZOS).convert("RGB")
diff = np.abs(np.asarray(comp.convert("RGB")).astype(int) - np.asarray(ref).astype(int)).mean()
print("adaptive composite mean abs diff:", round(float(diff), 2))
aa = np.asarray(fg_img)[..., 3]
ys, xs = np.nonzero(aa > 40)
print("fg bbox x", xs.min(), xs.max(), "y", ys.min(), ys.max(), "margins L/R/T/B:", xs.min(), 431 - xs.max(), ys.min(), 431 - ys.max())

# ---------- 2) 传统 mipmap + 圆形 ----------
master = Image.open(MASTER).convert("RGBA")
SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
os.makedirs(os.path.join(OUT, "mipmap-anydpi-v26"), exist_ok=True)
for d, s in SIZES.items():
    os.makedirs(os.path.join(OUT, "mipmap-" + d), exist_ok=True)
    ic = master.resize((s, s), Image.LANCZOS)
    ic.save(os.path.join(OUT, "mipmap-" + d, "ic_launcher.png"))
    rnd = ic.copy(); rnd.putalpha(circle_mask(s))
    rnd.save(os.path.join(OUT, "mipmap-" + d, "ic_launcher_round.png"))

XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
"""
for n in ("ic_launcher.xml", "ic_launcher_round.xml"):
    with open(os.path.join(OUT, "mipmap-anydpi-v26", n), "w", encoding="utf-8") as f:
        f.write(XML)

# ---------- 3) 备份旧图标（仅首次）+ 拷贝进工程 res ----------
if not os.path.exists(BACKUP):
    os.makedirs(BACKUP)
    for sub in ["drawable", "mipmap-mdpi", "mipmap-hdpi", "mipmap-xhdpi", "mipmap-xxhdpi", "mipmap-xxxhdpi"]:
        os.makedirs(os.path.join(BACKUP, sub), exist_ok=True)
    for n in ["ic_launcher_background.png", "ic_launcher_foreground.png"]:
        shutil.copy2(os.path.join(RES, "drawable", n), os.path.join(BACKUP, "drawable", n))
    for d in ["mipmap-mdpi", "mipmap-hdpi", "mipmap-xhdpi", "mipmap-xxhdpi", "mipmap-xxxhdpi"]:
        for n in ["ic_launcher.png", "ic_launcher_round.png"]:
            shutil.copy2(os.path.join(RES, d, n), os.path.join(BACKUP, d, n))
    print("backup done ->", BACKUP)
else:
    print("backup already exists (原始 V2-C 图标已在其中)")

copied = 0
for root, _, files in os.walk(OUT):
    rel = os.path.relpath(root, OUT)
    dst = os.path.join(RES, rel) if rel != "." else RES
    os.makedirs(dst, exist_ok=True)
    for n in files:
        shutil.copy2(os.path.join(root, n), os.path.join(dst, n))
        copied += 1
print("copied files to res:", copied)

# ---------- 4) 预览（自适应合成 / 66% 安全圆裁剪 / 圆角 / 圆形） ----------
Wv = 432
safe = Image.new("L", (Wv, Wv), 0)
ImageDraw.Draw(safe).ellipse((int(Wv * 0.17), int(Wv * 0.17), int(Wv * 0.83), int(Wv * 0.83)), fill=255)
bgc = (245, 241, 233)
tiles = [comp.convert("RGB")]
masked = Image.new("RGB", (Wv, Wv), bgc); masked.paste(comp.convert("RGB"), (0, 0), safe)
tiles.append(masked)
tiles.append(master.resize((Wv, Wv), Image.LANCZOS).convert("RGB").convert("RGBA"))
rnd = master.resize((Wv, Wv), Image.LANCZOS).convert("RGBA"); rnd.putalpha(circle_mask(Wv))
tiles.append(rnd)
vis = Image.new("RGB", (Wv * 4 + 30 * 5, Wv + 60), bgc)
x = 30
for t in tiles:
    if t.mode == "RGBA":
        vis.paste(t, (x, 30), t)
    else:
        vis.paste(t, (x, 30))
    x += Wv + 30
vis.save(os.path.join(BASE, "N4-图标效果检查.png"))
print("preview saved")
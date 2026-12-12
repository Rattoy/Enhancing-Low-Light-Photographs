"""Run the whole experiment:  python run.py
data/low/NN.png + data/high/NN.png   -> 15 LOL pairs (with reference)
data/own/*.jpg|png                   -> your own night photos (no reference)
Outputs go to results/.
"""
import glob, os
import numpy as np
import cv2
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from skimage import color, io, exposure, img_as_float

import lowlight as ll

OUT = "results"
os.makedirs(OUT, exist_ok=True)
CLIPS = [0.01, 0.02, 0.05, 0.10]
GAMMAS = [0.4, 0.5, 0.6, 0.7]


def load(p):
    return img_as_float(io.imread(p)[..., :3])


def methods(rgb):
    """name -> enhanced image. Insertion order = table order."""
    m = {"Input (dark)": rgb,
         "HE - RGB channels": ll.eq_rgb(rgb),
         "HE - V of HSV": ll.eq_hsv(rgb),
         "HE - L of Lab": ll.eq_lab(rgb)}
    for g in GAMMAS:
        m[f"Gamma {g}"] = ll.gamma(rgb, g)
    for c in CLIPS:
        m[f"CLAHE-L (clip {c})"] = ll.clahe_lab(rgb, c)
    for c in CLIPS:
        m[f"CLAHE-V (clip {c})"] = ll.clahe_hsv(rgb, c)
    return m


# ---------------------------------------------------------------- step 2: verify own histeq
def verify_histeq(files):
    mx_cv, mx_sk, lv64 = 0, 0.0, []
    for f in files:
        g = cv2.imread(f, cv2.IMREAD_GRAYSCALE)
        mine = ll.hist_eq(g, 256)
        mx_cv = max(mx_cv, int(np.abs(mine.astype(int) - cv2.equalizeHist(g).astype(int)).max()))
        sk = np.round(exposure.equalize_hist(g) * 255)           # float reference implementation
        mx_sk = max(mx_sk, float(np.abs(ll.hist_eq(g, 256, subtract_min=False).astype(float) - sk).max()))
        lv64.append((len(np.unique(ll.hist_eq(g, 64))), len(np.unique(mine))))
    txt = (f"Own hist_eq vs cv2.equalizeHist : max |diff| = {mx_cv} gray levels (0 = identical)\n"
           f"Own hist_eq vs skimage equalize_hist: max |diff| = {mx_sk:.0f} gray levels (same CDF/N convention)\n"
           f"Distinct output levels, n=64 (MATLAB default) vs n=256 : "
           f"{np.mean([a for a, _ in lv64]):.0f} vs {np.mean([b for _, b in lv64]):.0f} (average)")
    open(f"{OUT}/histeq_verification.txt", "w").write(txt + "\n")
    print(txt)


# ---------------------------------------------------------------- main experiment on LOL
lows = sorted(glob.glob("data/low/*.png"))
rows = []
cache = {}
for lp in lows:
    name = os.path.basename(lp)
    low, ref = load(lp), load(f"data/high/{name}")
    outs = methods(low)
    cache[name] = (low, ref, outs)
    for k, v in outs.items():
        rows.append(dict(image=name, method=k, **ll.evaluate(v, low, ref)))
    rows.append(dict(image=name, method="Reference (normal light)", **ll.evaluate(ref, low, ref)))

verify_histeq([p for p in lows])

df = pd.DataFrame(rows)
df.to_csv(f"{OUT}/metrics_per_image.csv", index=False)
order = list(dict.fromkeys(df.method))
df.loc[df.method == "Reference (normal light)", "PSNR"] = np.nan   # infinite by definition
tab = df.groupby("method").mean(numeric_only=True).loc[order].round(3)
tab.columns = ["PSNR (dB)", "SSIM", "dE2000 all", "dE2000 dark", "Hue err dark (deg)",
               "Noise dark (L std)", "Noise amp. (x)"]
tab.to_csv(f"{OUT}/comparison_table.csv")
with open(f"{OUT}/comparison_table.md", "w") as f:
    f.write(tab.to_markdown())
print(tab.to_string())

# win counts: how often is Lab better than RGB on 15 images
piv = df.pivot(index="image", columns="method")
for met in ["PSNR", "SSIM", "dE_dark"]:
    a, b = piv[met]["HE - L of Lab"], piv[met]["HE - RGB channels"]
    wins = int((a < b).sum()) if met == "dE_dark" else int((a > b).sum())
    print(f"Lab-L beats RGB on {met}: {wins}/{len(a)} images")


# ---------------------------------------------------------------- galleries
def show(ax, im, title=None):
    ax.imshow(np.clip(im, 0, 1)); ax.axis("off")
    if title: ax.set_title(title, fontsize=9)


# (1) colour-distortion gallery: images where RGB equalization hurts colour the most
rgbde = df[df.method == "HE - RGB channels"].set_index("image").dE_all
labde = df[df.method == "HE - L of Lab"].set_index("image").dE_all
pick = (rgbde - labde).sort_values(ascending=False).index[:6]
cols = ["Low-light input", "Reference", "HE per RGB channel", "dE map (RGB)",
        "HE on V (HSV)", "HE on L (Lab)", "dE map (Lab)"]
fig, axs = plt.subplots(len(pick), 7, figsize=(21, 2.45 * len(pick)))
for r, n in enumerate(pick):
    low, ref, o = cache[n]
    d_rgb = ll.delta_e(o["HE - RGB channels"], ref)
    d_lab = ll.delta_e(o["HE - L of Lab"], ref)
    ims = [low, ref, o["HE - RGB channels"], None, o["HE - V of HSV"], o["HE - L of Lab"], None]
    for c in range(7):
        ax = axs[r, c]
        if c == 3:
            ax.imshow(d_rgb, cmap="inferno", vmin=0, vmax=40); ax.axis("off")
            ax.text(5, 380, f"mean {d_rgb.mean():.1f}", color="w", fontsize=8)
        elif c == 6:
            ax.imshow(d_lab, cmap="inferno", vmin=0, vmax=40); ax.axis("off")
            ax.text(5, 380, f"mean {d_lab.mean():.1f}", color="w", fontsize=8)
        else:
            show(ax, ims[c])
        if r == 0: ax.set_title(cols[c], fontsize=11)
plt.suptitle("Colour distortion from per-channel RGB equalization (dE2000 maps: brighter = larger colour error vs reference)",
             fontsize=13)
plt.tight_layout(); plt.savefig(f"{OUT}/gallery_color_distortion.png", dpi=80); plt.close()

# (2) all methods on one image
n = pick[0]
low, ref, o = cache[n]
show_names = ["Input (dark)", "HE - RGB channels", "HE - V of HSV", "HE - L of Lab",
              "Gamma 0.4", "Gamma 0.5", "Gamma 0.7", "CLAHE-L (clip 0.01)",
              "CLAHE-L (clip 0.05)", "CLAHE-L (clip 0.1)"]
fig, axs = plt.subplots(3, 4, figsize=(16, 9.5))
show(axs[0, 0], ref, "Reference")
for ax, k in zip(axs.ravel()[1:], show_names):
    show(ax, o[k], k)
for ax in axs.ravel()[1 + len(show_names):]:
    ax.axis("off")
plt.tight_layout(); plt.savefig(f"{OUT}/gallery_all_methods.png", dpi=80); plt.close()

# (3) noise amplification zoom in a dark area
ys, xs = np.unravel_index(np.argmin(color.rgb2lab(low)[..., 0]), low.shape[:2])
y0, x0 = int(np.clip(ys - 40, 0, 320)), int(np.clip(xs - 40, 0, 520))
zk = ["Input (dark)", "HE - L of Lab", "Gamma 0.5", "CLAHE-L (clip 0.01)", "CLAHE-L (clip 0.1)"]
fig, axs = plt.subplots(1, 6, figsize=(18, 3.6))
show(axs[0], ref[y0:y0 + 80, x0:x0 + 80], "Reference (zoom)")
for ax, k in zip(axs[1:], zk):
    show(ax, o[k][y0:y0 + 80, x0:x0 + 80], k)
plt.suptitle("Zoom into the darkest region: noise amplification", fontsize=12)
plt.tight_layout(); plt.savefig(f"{OUT}/noise_zoom.png", dpi=80); plt.close()

# (4) bar chart of the table
sel = ["HE - RGB channels", "HE - V of HSV", "HE - L of Lab", "Gamma 0.5", "Gamma 0.6",
       "CLAHE-L (clip 0.01)", "CLAHE-L (clip 0.05)", "CLAHE-V (clip 0.01)"]
fig, axs = plt.subplots(1, 4, figsize=(20, 4.5))
for ax, (c, t) in zip(axs, [("PSNR (dB)", "PSNR (higher better)"), ("SSIM", "SSIM (higher better)"),
                            ("dE2000 dark", "Colour error in dark areas (lower better)"),
                            ("Noise amp. (x)", "Noise amplification in dark areas")]):
    ax.barh(sel, tab.loc[sel, c]); ax.set_title(t, fontsize=10); ax.invert_yaxis()
    if c != "PSNR (dB)": ax.set_yticklabels([])
plt.tight_layout(); plt.savefig(f"{OUT}/metrics_bars.png", dpi=80); plt.close()


# ---------------------------------------------------------------- own night photos (no reference)
own = sorted(glob.glob("data/own/*.*"))
if own:
    rows2 = []
    fig, axs = plt.subplots(len(own), 5, figsize=(17, 3.4 * len(own)), squeeze=False)
    for r, p in enumerate(own):
        im = load(p)
        sc = 600 / im.shape[1]
        im = np.clip(cv2.resize(im, None, fx=sc, fy=sc, interpolation=cv2.INTER_AREA), 0.0, 1.0)
        o = {"Input": im, "HE - RGB": ll.eq_rgb(im), "HE - Lab L": ll.eq_lab(im),
             "Gamma 0.5": ll.gamma(im, 0.5), "CLAHE-L 0.02": ll.clahe_lab(im, 0.02)}
        m = ll.dark_mask(im)
        n_in = ll.noise_level(im, m)
        for c, (k, v) in enumerate(o.items()):
            show(axs[r, c], v, k if r == 0 else None)
            if k != "Input":
                rows2.append(dict(photo=os.path.basename(p), method=k,
                                  noise_amp=ll.noise_level(v, m) / n_in,
                                  hue_shift_deg=ll.hue_error_deg(v[m][None], im[m][None], 3.0)))
    plt.tight_layout(); plt.savefig(f"{OUT}/gallery_own_photos.png", dpi=80); plt.close()
    pd.DataFrame(rows2).round(3).to_csv(f"{OUT}/own_photos_metrics.csv", index=False)
    print("own photos processed:", len(own))
else:
    print("No photos in data/own/ - add 5 of your own night photos there and re-run.")

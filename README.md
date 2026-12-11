# Enhancing Low-Light Photographs

Comparison of contrast-enhancement methods on low-light images, and why the **colour space** in which you
enhance matters. Implemented in Python (numpy / scikit-image / OpenCV) - each MATLAB function from the
assignment has a direct equivalent (see `lowlight.py` header).

## Files
| File | What it is |
|---|---|
| `lowlight.py` | all methods + metrics (histogram equalization written from scratch) |
| `run.py` | runs the whole experiment, writes everything into `results/` |
| `data/low`, `data/high` | 15 LOL pairs (dark input / normal-light reference) |
| `data/own/` | put your 5 own night photos here (no reference needed) and re-run `python run.py` |
| `results/comparison_table.md/.csv` | **deliverable 1** - comparison table (mean over 15 images) |
| `results/gallery_color_distortion.png` | **deliverable 2** - colour distortion from RGB equalization |
| `results/metrics_per_image.csv` | every metric for every image / method |
| `results/gallery_all_methods.png`, `noise_zoom.png`, `metrics_bars.png` | extra figures |

## What was done (by assignment step)
1. **Data** - 15 image pairs from the LOL dataset (training split, evenly spaced picks).
2. **Histogram equalization from scratch** (`hist_eq`): histogram -> cumulative histogram (CDF) ->
   `LUT(k) = round(255 * (CDF(k) - CDF_min) / (N - CDF_min))` -> apply as a look-up table.
   Verified: identical (max difference 0 gray levels) to `cv2.equalizeHist`, and, with the plain `CDF/N` convention
   (`subtract_min=False`), identical to `skimage.exposure.equalize_hist`. `n_levels=64` reproduces MATLAB's default
   `histeq(I)` (only 64 output levels) - we use 256 as the task requires.
3. **Three ways to apply it:** (a) separately on R, G, B; (b) on V of HSV; (c) on L of Lab (L/100 -> [0,1] first).
4. **Gamma** `I.^g` with g = 0.4, 0.5, 0.6, 0.7, and **CLAHE** with ClipLimit = 0.01, 0.02, 0.05, 0.1
   (normalized 0-1 as in `adapthisteq`), applied on L (Lab) and, for comparison, on V (HSV).
5. **Metrics vs the reference:**
   PSNR, SSIM; colour error dE2000 (whole image and dark areas); hue-angle error in dark areas;
   noise amplification = std of the high-pass residual of L inside the darkest 30% of pixels of the input,
   divided by the same value for the input. "Dark areas" are always defined on the input image.

## Results (mean of 15 images)
| method                   |   PSNR (dB) |   SSIM |   dE2000 all |   dE2000 dark |   Hue err dark (deg) |   Noise dark (L std) |   Noise amp. (x) |
|:-------------------------|------------:|-------:|-------------:|--------------:|---------------------:|---------------------:|-----------------:|
| Input (dark)             |       6.196 |  0.134 |       42.366 |        23.695 |               43.25  |                0.44  |            1     |
| HE - RGB channels        |      16.073 |  0.407 |       17.05  |        19.92  |               50.497 |                6.854 |           21.919 |
| HE - V of HSV            |      15.373 |  0.386 |       17.46  |        19.922 |               41.655 |                5.984 |           19.013 |
| HE - L of Lab            |      16.578 |  0.475 |       13.207 |        16.979 |               43.211 |                7.084 |           23.473 |
| Gamma 0.4                |      11.546 |  0.547 |       25.092 |        17.869 |               44.075 |                3.226 |            9.951 |
| Gamma 0.5                |       9.619 |  0.472 |       30.448 |        19.424 |               43.701 |                2.293 |            6.553 |
| Gamma 0.6                |       8.372 |  0.385 |       34.556 |        20.863 |               43.6   |                1.639 |            4.367 |
| Gamma 0.7                |       7.53  |  0.302 |       37.585 |        21.995 |               43.601 |                1.171 |            2.944 |
| CLAHE-L (clip 0.01)      |      10.368 |  0.418 |       28.288 |        20.821 |               43.25  |                2.668 |            7.37  |
| CLAHE-L (clip 0.02)      |      12.231 |  0.419 |       22.259 |        18.57  |               43.251 |                4.418 |           12.536 |
| CLAHE-L (clip 0.05)      |      13.716 |  0.349 |       17.356 |        16.153 |               43.412 |                7.696 |           22.81  |
| CLAHE-L (clip 0.1)       |      13.225 |  0.31  |       17.577 |        16.985 |               43.514 |               10.07  |           30.72  |
| CLAHE-V (clip 0.01)      |       9.485 |  0.364 |       30.993 |        21.175 |               44.541 |                2.164 |            5.459 |
| CLAHE-V (clip 0.02)      |      10.738 |  0.393 |       27.126 |        20.168 |               44.182 |                3.244 |            8.306 |
| CLAHE-V (clip 0.05)      |      12.42  |  0.344 |       22.518 |        19.6   |               43.385 |                5.595 |           15.288 |
| CLAHE-V (clip 0.1)       |      12.919 |  0.294 |       21.093 |        20.467 |               42.752 |                7.901 |           22.876 |
| Reference (normal light) |     nan     |  1     |        0     |         0     |                0     |                3.08  |            9.183 |

Reference row: the normal-light ground truth, shown only as a noise baseline (its own noise is 9.18x the input's).
Lab-L equalization beats per-channel RGB equalization on SSIM in 15/15 images, on dark-area colour error in 13/15,
and on PSNR in 8/15 (mean PSNR 16.6 vs 16.1 dB).

## Findings
* **RGB per-channel equalization distorts colour.** Each channel gets its own curve, so R:G:B ratios (= hue)
  change; the gallery shows colour casts (greens/magenta) and coloured speckle noise. It has the worst hue error
  in dark areas (50 deg vs 43 deg for the untouched input) and a worse colour error than Lab-L (dE 17.1 vs 13.2).
* **Equalizing only a lightness channel (V or L) leaves hue unchanged**, so no *new* hue shifts appear.
  But: the LOL inputs are so dark that their chroma is almost zero. Lab-L therefore comes out visibly grey/desaturated
  (it scores best on dE partly because grey is a "safe" colour guess), while HSV-V keeps S and looks vivid but with a
  greenish/yellowish cast. Neither recovers the true colours; lightness-only methods cannot invent chroma.
* **Noise is the real price.** Dark areas are mostly sensor noise; every method that stretches them amplifies it:
  HE 19-23x, CLAHE 7x (clip 0.01) up to 31x (clip 0.1), gamma 3-10x. Higher clip limit = more local contrast
  and lower colour error, but more noise (and SSIM drops).
* **Gamma** is the gentlest: highest SSIM (0.55 at g = 0.4) and lowest noise, but with g >= 0.5 the LOL images stay
  too dark (PSNR 7.5-9.6 dB).
* **CLAHE-L with clip ~0.05** has the lowest dark-area colour error (16.2 vs 17.0 for HE-Lab), but its PSNR (13.7 dB) is
  below global HE-Lab (16.6 dB): these images need a large *global* brightness gain, which global HE provides.
  CLAHE's advantage (local contrast) matters more on unevenly lit scenes.
* Caveat: 15 images, and PSNR/SSIM/dE do not capture perceived quality well; the hue error in very dark areas is itself
  noisy (the input already has a 43 deg error vs the reference).

## Recommendation: which method, when
| Situation | Use |
|---|---|
| Extremely dark image, need overall brightness fast | **Histogram equalization on L (Lab)** (or V of HSV); never per-channel RGB |
| Moderately under-exposed image, want natural look and little noise | **Gamma (0.5-0.7)** (use lower g only for very dark scenes) |
| Uneven lighting, want local detail | **CLAHE on L (Lab)**, clip 0.01-0.02 for clean images, up to 0.05 if you accept more noise |
| Any method on a noisy photo | denoise (before or after) - the enhancement amplifies noise 5-30x |
| Need saturated colours back | lightness-only methods are not enough: add chroma scaling / a Retinex or learned method |

Rule of thumb: **enhance luminance, protect chrominance** - operate on a lightness channel of a perceptual space
(L of Lab), not on R, G, B independently.

## Not done yet
* **Your 5 own night photos**: put them in `data/own/` and run `python run.py`; it writes
  `results/gallery_own_photos.png` and `results/own_photos_metrics.csv` (no PSNR/SSIM there since there is no reference;
  noise amplification and hue shift vs the input are reported instead).

## Run
```
pip install numpy scipy scikit-image opencv-python pandas matplotlib tabulate
python run.py
```

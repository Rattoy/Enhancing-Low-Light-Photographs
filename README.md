# Enhancing Low-Light Photographs (MATLAB)

Run **`main.m`** - it reproduces every result into `results/`. Requires MATLAB (R2020a+) with the Image Processing Toolbox.

| File | Purpose |
|---|---|
| `main.m` | main script: data, verification, all methods, metrics, table, galleries |
| `my_histeq.m` | histogram equalization **from scratch** (cumulative histogram -> LUT); no `histeq`/`imhist` |
| `he_apply.m` | applies it (a) per RGB channel, (b) to V of HSV, (c) to L of Lab (L/100 first) |
| `enhance_all.m` | all methods: HE x3, gamma 0.4-0.7 (`I.^g`), CLAHE (`adapthisteq`) with ClipLimit 0.01/0.02/0.05/0.1 on L and V |
| `eval_metrics.m` | PSNR, SSIM, CIE76 dE (all / dark areas), hue error, noise amplification in dark areas |
| `verify_histeq.m` | compares `my_histeq(I,256)` with built-in `histeq(I,256)` - used **only** for verification |
| `data/low`, `data/high` | 15 LOL image pairs |
| `data/own/` | put your 5 own night photos here (jpg/png) |

Built-ins used are only those named in the task (`rgb2hsv`, `rgb2lab`, `imadjust`-equivalent `.^`, `adapthisteq`, `psnr`, `ssim`)
plus generic helpers (`imgaussfilt`, `imresize`). Outputs: `comparison_table.csv/.md`, `gallery_color_distortion.png`,
`gallery_all_methods.png`, `noise_zoom.png`, `metrics_bars.png`, `metrics_per_image.csv`, `histeq_verification.txt`, and for your own photos
`gallery_own_photos.png` + `own_photos_metrics.csv`.

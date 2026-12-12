"""Core functions for the low-light enhancement project.

Python equivalents of the MATLAB functions named in the assignment:
  histeq(I,256)  -> hist_eq()          (written from scratch, cumulative histogram)
  rgb2hsv/hsv2rgb-> skimage.color
  rgb2lab/lab2rgb-> skimage.color      (L is 0..100, scaled to 0..1 before equalizing)
  imadjust/I.^g  -> gamma()
  adapthisteq    -> skimage.exposure.equalize_adapthist (ClipLimit is normalized 0..1, same as MATLAB)
  psnr/ssim      -> skimage.metrics
"""
import numpy as np
from skimage import color, exposure
from skimage.metrics import peak_signal_noise_ratio, structural_similarity
from scipy.ndimage import gaussian_filter


# --------------------------------------------------------------------------
# 1. Histogram equalization from scratch
# --------------------------------------------------------------------------
def hist_eq(img_u8, n_levels=256, subtract_min=True):
    """Histogram equalization of a uint8 2-D image using the cumulative histogram.

    LUT(k) = round( (n_levels-1) * (CDF(k) - CDF_min) / (N - CDF_min) )
    n_levels=256 -> full range (what we want).
    subtract_min=False -> plain LUT = CDF/N (the convention used by skimage).
    n_levels=64  -> MATLAB's *default* histeq(I): output only has 64 distinct gray levels.
    """
    hist = np.bincount(img_u8.ravel(), minlength=256)
    cdf = np.cumsum(hist)
    cdf_min = cdf[np.nonzero(hist)[0][0]] if subtract_min else 0   # CDF at first occupied bin
    N = img_u8.size
    denom = max(N - cdf_min, 1)
    lut = np.round((n_levels - 1) * (cdf - cdf_min) / denom)
    lut = np.clip(lut, 0, n_levels - 1)
    if n_levels != 256:                             # stretch the n levels back onto 0..255 for display
        lut = np.round(lut * 255.0 / (n_levels - 1))
    return lut.astype(np.uint8)[img_u8]


def _eq_float01(ch, n_levels=256):
    """Equalize a float channel in [0,1] (quantized to 8 bit, like histeq on a double image)."""
    u8 = np.round(np.clip(ch, 0, 1) * 255).astype(np.uint8)
    return hist_eq(u8, n_levels).astype(np.float64) / 255.0


# --------------------------------------------------------------------------
# 2. Three ways to apply equalization
# --------------------------------------------------------------------------
def eq_rgb(rgb):
    """(a) every R, G, B channel separately."""
    return np.stack([_eq_float01(rgb[..., c]) for c in range(3)], axis=-1)


def eq_hsv(rgb):
    """(b) only the V channel of HSV."""
    hsv = color.rgb2hsv(rgb)
    hsv[..., 2] = _eq_float01(hsv[..., 2])
    return np.clip(color.hsv2rgb(hsv), 0, 1)


def eq_lab(rgb):
    """(c) only the L channel of Lab (L: 0..100 -> 0..1 first)."""
    lab = color.rgb2lab(rgb)
    lab[..., 0] = _eq_float01(lab[..., 0] / 100.0) * 100.0
    return np.clip(color.lab2rgb(lab), 0, 1)


# --------------------------------------------------------------------------
# 3. Gamma and CLAHE
# --------------------------------------------------------------------------
def gamma(rgb, g):
    """I.^g  (same as imadjust(I,[],[],g)); g<1 brightens."""
    return np.clip(rgb, 0, 1) ** g


def clahe_lab(rgb, clip):
    """CLAHE on the L channel of Lab."""
    lab = color.rgb2lab(rgb)
    lab[..., 0] = exposure.equalize_adapthist(np.clip(lab[..., 0] / 100.0, 0.0, 1.0), clip_limit=clip) * 100.0
    return np.clip(color.lab2rgb(lab), 0, 1)


def clahe_hsv(rgb, clip):
    """CLAHE on the V channel of HSV."""
    hsv = color.rgb2hsv(rgb)
    hsv[..., 2] = exposure.equalize_adapthist(np.clip(hsv[..., 2], 0.0, 1.0), clip_limit=clip)
    return np.clip(color.hsv2rgb(hsv), 0, 1)


# --------------------------------------------------------------------------
# 4. Metrics
# --------------------------------------------------------------------------
def psnr(a, b):
    return peak_signal_noise_ratio(b, a, data_range=1.0)


def ssim(a, b):
    return structural_similarity(b, a, channel_axis=2, data_range=1.0)


def dark_mask(low_rgb, frac=0.3):
    """Darkest `frac` of the pixels of the *input* image (by Lab L)."""
    L = color.rgb2lab(low_rgb)[..., 0]
    return L <= np.quantile(L, frac)


def delta_e(a, b):
    """Per-pixel CIEDE2000 colour difference."""
    return color.deltaE_ciede2000(color.rgb2lab(a), color.rgb2lab(b))


def hue_error_deg(a, b, min_chroma=8.0):
    """Mean absolute hue-angle difference (deg) in Lab, only where the reference has real colour."""
    la, lb = color.rgb2lab(a), color.rgb2lab(b)
    ha = np.arctan2(la[..., 2], la[..., 1])
    hb = np.arctan2(lb[..., 2], lb[..., 1])
    d = np.abs(np.angle(np.exp(1j * (ha - hb))))
    chroma_b = np.hypot(lb[..., 1], lb[..., 2])
    m = chroma_b > min_chroma
    return np.degrees(d[m].mean()) if m.any() else np.nan


def noise_level(rgb, mask):
    """Std of the high-pass residual of L (L - gaussian(L, 1)) inside `mask` (Lab L units)."""
    L = color.rgb2lab(rgb)[..., 0]
    res = L - gaussian_filter(L, 1.0)
    return float(res[mask].std())


def evaluate(out, low, ref):
    """All metrics for one (output, input, reference) triple."""
    m = dark_mask(low)
    de = delta_e(out, ref)
    n_in = noise_level(low, m)
    return dict(
        PSNR=psnr(out, ref),
        SSIM=ssim(out, ref),
        dE_all=de.mean(),
        dE_dark=de[m].mean(),
        hue_err_dark=hue_error_deg(out[m][None], ref[m][None]),
        noise_dark=noise_level(out, m),
        noise_amp=noise_level(out, m) / max(n_in, 1e-9),
    )

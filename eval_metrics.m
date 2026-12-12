function m = eval_metrics(out, low, ref)
%EVAL_METRICS  PSNR, SSIM, colour error, hue error and noise amplification.
%   out, low, ref : RGB double [0,1].  "Dark areas" = darkest 30% pixels (Lab L) of the INPUT.
    mask  = dark_mask(low, 0.3);
    labO  = rgb2lab(min(max(out, 0), 1));
    labR  = rgb2lab(ref);

    m.PSNR = psnr(out, ref);
    s = 0;                                           % ssim on 3 channels, averaged
    for c = 1:3, s = s + ssim(out(:,:,c), ref(:,:,c)); end
    m.SSIM = s / 3;

    dE = sqrt(sum((labO - labR).^2, 3));             % CIE76 colour difference
    m.dE_all  = mean(dE(:));
    m.dE_dark = mean(dE(mask));

    hO = atan2(labO(:,:,3), labO(:,:,2));            % hue angle error, only where reference has real colour
    hR = atan2(labR(:,:,3), labR(:,:,2));
    d  = abs(angle(exp(1i * (hO - hR))));
    mm = mask & (hypot(labR(:,:,2), labR(:,:,3)) > 8);
    m.hue_err_dark = rad2deg(mean(d(mm)));

    nIn = noise_level(low, mask);
    m.noise_dark = noise_level(out, mask);
    m.noise_amp  = m.noise_dark / max(nIn, 1e-9);
end

function mask = dark_mask(rgb, frac)
    L = rgb2lab(rgb);  L = L(:,:,1);
    Ls = sort(L(:));
    mask = L <= Ls(ceil(frac * numel(Ls)));
end

function s = noise_level(rgb, mask)
% std of the high-pass residual of L (L - gaussian(L,1)) inside the mask
    L = rgb2lab(min(max(rgb, 0), 1));  L = L(:,:,1);
    res = L - imgaussfilt(L, 1);
    s = std(res(mask));
end

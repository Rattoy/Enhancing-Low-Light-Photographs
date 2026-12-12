function out = my_histeq(I, nLevels)
%MY_HISTEQ  Histogram equalization FROM SCRATCH (cumulative histogram).
%   out = my_histeq(I)          uint8 image, 256 output levels
%   out = my_histeq(I, 64)      64 output levels (histeq's default behaviour)
%
%   LUT(k) = round( (nLevels-1) * (CDF(k) - CDF_min) / (N - CDF_min) )
%   Does not call histeq / imhist / histeq-like built-ins.
    if nargin < 2, nLevels = 256; end
    I = uint8(I);
    h = accumarray(double(I(:)) + 1, 1, [256 1]);   % histogram, bins 0..255
    c = cumsum(h);                                   % cumulative histogram (CDF)
    cmin = c(find(h > 0, 1, 'first'));               % CDF at first occupied bin
    N = numel(I);
    lut = round((nLevels - 1) * (c - cmin) / max(N - cmin, 1));
    lut = min(max(lut, 0), nLevels - 1);
    if nLevels ~= 256                                % stretch back to 0..255 for display
        lut = round(lut * 255 / (nLevels - 1));
    end
    out = uint8(lut(double(I) + 1));
end

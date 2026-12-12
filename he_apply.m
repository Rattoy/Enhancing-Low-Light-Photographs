function out = he_apply(rgb, mode)
%HE_APPLY  Apply my_histeq to an RGB image (double, [0,1]) in one of 3 ways.
%   mode = 'rgb' : each R, G, B channel separately
%          'hsv' : V channel of HSV only (rgb2hsv / hsv2rgb)
%          'lab' : L channel of Lab only (rgb2lab / lab2rgb), L scaled 0..100 -> 0..1 first
    switch mode
        case 'rgb'
            out = cat(3, eq01(rgb(:,:,1)), eq01(rgb(:,:,2)), eq01(rgb(:,:,3)));
        case 'hsv'
            hsv = rgb2hsv(rgb);
            hsv(:,:,3) = eq01(hsv(:,:,3));
            out = hsv2rgb(hsv);
        case 'lab'
            lab = rgb2lab(rgb);
            lab(:,:,1) = eq01(lab(:,:,1) / 100) * 100;
            out = lab2rgb(lab);
        otherwise
            error('mode must be rgb, hsv or lab');
    end
    out = min(max(out, 0), 1);
end

function y = eq01(ch)
% equalize a double channel in [0,1] (quantized to 8 bit, like histeq on a double image)
    u8 = uint8(round(min(max(ch, 0), 1) * 255));
    y = double(my_histeq(u8, 256)) / 255;
end

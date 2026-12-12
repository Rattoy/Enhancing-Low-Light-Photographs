function [names, imgs] = enhance_all(rgb, gammas, clips)
%ENHANCE_ALL  Every method of the study applied to one RGB image (double, [0,1]).
    names = {'Input (dark)', 'HE - RGB channels', 'HE - V of HSV', 'HE - L of Lab'};
    imgs  = {rgb, he_apply(rgb, 'rgb'), he_apply(rgb, 'hsv'), he_apply(rgb, 'lab')};
    for g = gammas                                   % gamma: I.^g  (== imadjust(I,[],[],g))
        names{end+1} = sprintf('Gamma %.1f', g);     %#ok<AGROW>
        imgs{end+1}  = min(max(rgb, 0), 1) .^ g;     %#ok<AGROW>
    end
    lab = rgb2lab(rgb);  hsv = rgb2hsv(rgb);
    for c = clips                                    % CLAHE on L of Lab
        l2 = lab;  l2(:,:,1) = adapthisteq(min(max(lab(:,:,1)/100, 0), 1), 'ClipLimit', c) * 100;
        names{end+1} = sprintf('CLAHE-L (clip %.2f)', c);  %#ok<AGROW>
        imgs{end+1}  = min(max(lab2rgb(l2), 0), 1);        %#ok<AGROW>
    end
    for c = clips                                    % CLAHE on V of HSV
        h2 = hsv;  h2(:,:,3) = adapthisteq(hsv(:,:,3), 'ClipLimit', c);
        names{end+1} = sprintf('CLAHE-V (clip %.2f)', c);  %#ok<AGROW>
        imgs{end+1}  = min(max(hsv2rgb(h2), 0), 1);        %#ok<AGROW>
    end
end

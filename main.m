%% MAIN  - reproduces every result of "Enhancing Low-Light Photographs"
%  Requirements: MATLAB + Image Processing Toolbox (R2020a or newer).
%  Data:   data/low/*.png, data/high/*.png  (15 LOL pairs, same file names)
%          data/own/*.jpg|png               (your own night photos, no reference)
%  Output: results/
clear; clc; close all;
cd(fileparts(mfilename('fullpath')));
outDir = 'results';  if ~exist(outDir, 'dir'), mkdir(outDir); end

GAMMAS = [0.4 0.5 0.6 0.7];
CLIPS  = [0.01 0.02 0.05 0.10];
metricNames = {'PSNR','SSIM','dE_all','dE_dark','hue_err_dark','noise_dark','noise_amp'};

%% 1. data
d = dir(fullfile('data','low','*.png'));  [~, ix] = sort({d.name});  d = d(ix);
nImg = numel(d);
lowPaths = cellfun(@(n) fullfile('data','low',n), {d.name}, 'UniformOutput', false);

%% 2. verify the from-scratch histogram equalization against histeq(I,256)
verify_histeq(lowPaths, fullfile(outDir, 'histeq_verification.txt'));

%% 3-5. run all methods + metrics
[names0, ~] = enhance_all(rand(64,64,3), GAMMAS, CLIPS);      % just to get method names
nM = numel(names0);
R = nan(nImg, nM + 1, numel(metricNames));                         % last "method" = reference image
keep = struct('low', {}, 'ref', {}, 'rgb', {}, 'hsv', {}, 'lab', {});
for i = 1:nImg
    low = im2double(imread(fullfile('data','low',  d(i).name)));
    ref = im2double(imread(fullfile('data','high', d(i).name)));
    [~, imgs] = enhance_all(low, GAMMAS, CLIPS);
    for k = 1:nM
        R(i,k,:) = reshape(struct2array_(eval_metrics(imgs{k}, low, ref), metricNames), 1, 1, []);
    end
    R(i,nM+1,:) = reshape(struct2array_(eval_metrics(ref, low, ref), metricNames), 1, 1, []);
    keep(i).low = im2uint8(low);       keep(i).ref = im2uint8(ref);
    keep(i).rgb = im2uint8(imgs{2});   keep(i).hsv = im2uint8(imgs{3});   keep(i).lab = im2uint8(imgs{4});
    fprintf('image %d/%d done\n', i, nImg);
end
allNames = [names0, {'Reference (normal light)'}];
R(:, nM+1, 1) = NaN;                                               % PSNR of the reference is infinite

%% comparison table (mean over images)
meanR = squeeze(mean(R, 1, 'omitnan'));                            % (nM+1) x 7
T = array2table(round(meanR, 3), 'VariableNames', metricNames, 'RowNames', allNames);
writetable(T, fullfile(outDir, 'comparison_table.csv'), 'WriteRowNames', true);
fid = fopen(fullfile(outDir, 'comparison_table.md'), 'w');
fprintf(fid, '| method | %s |\n|---|%s\n', strjoin(metricNames, ' | '), repmat('---|', 1, numel(metricNames)));
for k = 1:nM+1
    fprintf(fid, '| %s | %s |\n', allNames{k}, strjoin(arrayfun(@(v) sprintf('%.3f', v), meanR(k,:), 'UniformOutput', false), ' | '));
end
fclose(fid);
disp(T);

rows = {};                                                         % per-image csv
for i = 1:nImg, for k = 1:nM+1
    rows(end+1, :) = [{d(i).name, allNames{k}}, num2cell(squeeze(R(i,k,:))')]; %#ok<SAGROW>
end, end
writetable(cell2table(rows, 'VariableNames', [{'image','method'}, metricNames]), fullfile(outDir, 'metrics_per_image.csv'));

iRGB = 2; iHSV = 3; iLab = 4;
fprintf('Lab-L beats RGB: SSIM %d/%d, PSNR %d/%d, dE_dark %d/%d images\n', ...
    sum(R(:,iLab,2) > R(:,iRGB,2)), nImg, sum(R(:,iLab,1) > R(:,iRGB,1)), nImg, sum(R(:,iLab,4) < R(:,iRGB,4)), nImg);

%% 6. GALLERY: colour distortion of per-channel RGB equalization (6 worst images vs Lab)
[~, order] = sort(R(:,iRGB,3) - R(:,iLab,3), 'descend');
pick = order(1:min(6, nImg));
titles = {'Low-light input','Reference','HE per RGB channel','dE map (RGB)','HE on V (HSV)','HE on L (Lab)','dE map (Lab)'};
fig = figure('Visible','off','Position',[0 0 1800 230*numel(pick)]);
tl = tiledlayout(numel(pick), 7, 'TileSpacing','none', 'Padding','compact');
for r = 1:numel(pick)
    kp = keep(pick(r));  ref = im2double(kp.ref);
    dRGB = sqrt(sum((rgb2lab(im2double(kp.rgb)) - rgb2lab(ref)).^2, 3));
    dLab = sqrt(sum((rgb2lab(im2double(kp.lab)) - rgb2lab(ref)).^2, 3));
    for c = 1:7
        ax = nexttile;
        switch c
            case 1, imshow(kp.low);  case 2, imshow(kp.ref);  case 3, imshow(kp.rgb);
            case 5, imshow(kp.hsv);  case 6, imshow(kp.lab);
            case 4, imagesc(dRGB, [0 40]); axis image off; colormap(ax, hot);
                    text(5, size(dRGB,1)-15, sprintf('mean %.1f', mean(dRGB(:))), 'Color','w');
            case 7, imagesc(dLab, [0 40]); axis image off; colormap(ax, hot);
                    text(5, size(dLab,1)-15, sprintf('mean %.1f', mean(dLab(:))), 'Color','w');
        end
        if r == 1, title(titles{c}); end
    end
end
title(tl, 'Colour distortion from per-channel RGB equalization (dE maps: brighter = larger colour error vs reference)');
save_fig(fig, fullfile(outDir, 'gallery_color_distortion.png'));

%% all methods on one image + noise zoom
low = im2double(keep(pick(1)).low);  ref = im2double(keep(pick(1)).ref);
[nm, im] = enhance_all(low, GAMMAS, CLIPS);
show = [1 2 3 4 5 6 8 9 11 12];                                    % indices into nm
fig = figure('Visible','off','Position',[0 0 1600 950]);
tiledlayout(3, 4, 'TileSpacing','compact', 'Padding','compact');
nexttile; imshow(ref); title('Reference');
for s = show, nexttile; imshow(im{s}); title(nm{s}); end
save_fig(fig, fullfile(outDir, 'gallery_all_methods.png'));

L = rgb2lab(low);  [~, idx] = min(reshape(L(:,:,1), [], 1));  [yy, xx] = ind2sub(size(L(:,:,1)), idx);
y0 = min(max(yy-40, 1), size(low,1)-79);  x0 = min(max(xx-40, 1), size(low,2)-79);
zi = [1 4 6 9 12];
fig = figure('Visible','off','Position',[0 0 1800 360]);
tiledlayout(1, 6, 'TileSpacing','compact', 'Padding','compact');
nexttile; imshow(ref(y0:y0+79, x0:x0+79, :)); title('Reference (zoom)');
for s = zi, nexttile; imshow(im{s}(y0:y0+79, x0:x0+79, :)); title(nm{s}); end
save_fig(fig, fullfile(outDir, 'noise_zoom.png'));

%% bar chart of the main metrics
sel = [2 3 4 6 7 9 11 13];
fig = figure('Visible','off','Position',[0 0 1800 420]);
tiledlayout(1, 4, 'TileSpacing','compact', 'Padding','compact');
for mi = [1 2 4 7]
    nexttile; barh(meanR(sel, mi)); set(gca, 'YTick', 1:numel(sel), 'YTickLabel', allNames(sel), 'YDir', 'reverse');
    title(metricNames{mi}, 'Interpreter', 'none');
end
save_fig(fig, fullfile(outDir, 'metrics_bars.png'));

%% own night photos (no reference): noise amplification and hue shift vs the input
ownFiles = [dir(fullfile('data','own','*.jpg')); dir(fullfile('data','own','*.jpeg')); dir(fullfile('data','own','*.png'))];
if isempty(ownFiles)
    fprintf('No photos in data/own/ - add 5 of your own night photos there and re-run.\n');
else
    fig = figure('Visible','off','Position',[0 0 1700 340*numel(ownFiles)]);
    tiledlayout(numel(ownFiles), 5, 'TileSpacing','none', 'Padding','compact');
    orows = {};
    for p = 1:numel(ownFiles)
        im0 = im2double(imread(fullfile('data','own', ownFiles(p).name)));
        im0 = imresize(im0(:,:,1:3), 600 / size(im0, 2));
        o = {im0, he_apply(im0,'rgb'), he_apply(im0,'lab'), min(max(im0,0),1).^0.5, ...
             clahe_lab_(im0, 0.02)};
        on = {'Input','HE - RGB','HE - Lab L','Gamma 0.5','CLAHE-L 0.02'};
        Lin = rgb2lab(im0); Ls = sort(reshape(Lin(:,:,1),[],1)); mk = Lin(:,:,1) <= Ls(ceil(0.3*numel(Ls)));
        nin = std_hp_(im0, mk);
        for c = 1:5
            nexttile; imshow(o{c}); if p == 1, title(on{c}); end
            if c > 1
                lo = rgb2lab(o{c});
                dh = abs(angle(exp(1i*(atan2(lo(:,:,3),lo(:,:,2)) - atan2(Lin(:,:,3),Lin(:,:,2))))));
                mm = mk & (hypot(Lin(:,:,2), Lin(:,:,3)) > 3);
                orows(end+1,:) = {ownFiles(p).name, on{c}, std_hp_(o{c}, mk)/nin, rad2deg(mean(dh(mm)))}; %#ok<SAGROW>
            end
        end
    end
    save_fig(fig, fullfile(outDir, 'gallery_own_photos.png'));
    writetable(cell2table(orows, 'VariableNames', {'photo','method','noise_amp','hue_shift_deg'}), fullfile(outDir, 'own_photos_metrics.csv'));
end
disp('Done. See the results/ folder.');

%% ---- local helpers ----
function v = struct2array_(s, fields)
    v = cellfun(@(f) s.(f), fields);
end
function save_fig(fig, path)
    path = fullfile(pwd, path);                      % absolute path
    folder = fileparts(path);
    if ~exist(folder, 'dir'), mkdir(folder); end
    try
        exportgraphics(fig, path, 'Resolution', 100);
    catch ME
        warning('exportgraphics failed (%s) - falling back to print', ME.message);
        print(fig, path, '-dpng', '-r100');
    end
    close(fig);
end
function out = clahe_lab_(rgb, clip)
    lab = rgb2lab(rgb); lab(:,:,1) = adapthisteq(min(max(lab(:,:,1)/100,0),1), 'ClipLimit', clip) * 100;
    out = min(max(lab2rgb(lab), 0), 1);
end
function s = std_hp_(rgb, mask)
    L = rgb2lab(min(max(rgb,0),1)); L = L(:,:,1);
    r = L - imgaussfilt(L, 1);  s = std(r(mask));
end

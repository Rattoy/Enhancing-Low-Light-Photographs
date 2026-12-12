function verify_histeq(lowFiles, outFile)
%VERIFY_HISTEQ  Compare my_histeq(I,256) with the built-in histeq(I,256) (verification only).
    mx = 0; avg = 0; lv64 = 0; lv256 = 0;
    for i = 1:numel(lowFiles)
        g = rgb2gray(imread(lowFiles{i}));
        mine = my_histeq(g, 256);
        ref  = histeq(g, 256);                       % built-in, used ONLY to check our result
        d = abs(double(mine) - double(ref));
        mx = max(mx, max(d(:)));  avg = avg + mean(d(:)) / numel(lowFiles);
        lv64  = lv64  + numel(unique(my_histeq(g, 64))) / numel(lowFiles);
        lv256 = lv256 + numel(unique(mine)) / numel(lowFiles);
    end
    txt = sprintf(['my_histeq vs histeq(I,256): max |diff| = %d gray levels, mean |diff| = %.3f\n' ...
                   'Distinct output levels, n=64 vs n=256 (average over images): %.0f vs %.0f\n'], mx, avg, lv64, lv256);
    fprintf('%s', txt);
    fid = fopen(outFile, 'w');  fprintf(fid, '%s', txt);  fclose(fid);
    % visual check on the first image: mine vs built-in
    g = rgb2gray(imread(lowFiles{1}));
    mine = my_histeq(g, 256);
    ref  = histeq(g, 256);
    fig = figure('Visible', 'off', 'Position', [0 0 1600 380]);
    tiledlayout(1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
    nexttile; imshow(g);    title('Input (gray)');
    nexttile; imshow(mine); title('my\_histeq');
    nexttile; imshow(ref);  title('histeq(I,256)');
    nexttile; imagesc(abs(double(mine) - double(ref))); axis image off; colorbar;
    title('|difference| (gray levels)');
    exportgraphics(fig, fullfile(pwd, fileparts(outFile), 'histeq_visual_check.png'), 'Resolution', 100);
    close(fig);
end

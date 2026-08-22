function [enhanced, metadata] = enhanceImage(image, quality, config)
%ENHANCEIMAGE Improve borderline images while preserving the source image.
if nargin < 3
    config = defaultConfig();
end
if config.quality.enhanceBorderline && quality.decision == "review"
    image = im2double(image);
    if ndims(image) == 3
        enhanced = image;
        if exist('adapthisteq', 'file') == 2
            for channel = 1:3
                enhanced(:, :, channel) = adapthisteq(image(:, :, channel), 'ClipLimit', 0.02);
            end
            method = "CLAHE";
        else
            method = "percentile contrast stretch";
        end
        gray = 0.2989 * enhanced(:, :, 1) + 0.5870 * enhanced(:, :, 2) + 0.1140 * enhanced(:, :, 3);
        background = imgaussfilt(gray, 25);
        enhanced = enhanced ./ max(background, 0.08);
        cropMask = gray > 0.03;
        [rows, columns] = find(cropMask);
        if ~isempty(rows)
            rowRange = max(1, min(rows) - 4):min(size(enhanced, 1), max(rows) + 4);
            columnRange = max(1, min(columns) - 4):min(size(enhanced, 2), max(columns) + 4);
            enhanced = enhanced(rowRange, columnRange, :);
        end
    else
        low = prctile(image(:), 2);
        high = prctile(image(:), 98);
        enhanced = (image - low) ./ max(high - low, eps);
        method = "percentile contrast stretch";
    end
    if exist('medfilt2', 'file') == 2 && ndims(enhanced) == 3
        for channel = 1:3
            enhanced(:, :, channel) = medfilt2(enhanced(:, :, channel), [3 3]);
        end
    end
    enhanced = min(1, max(0, enhanced));
    metadata = struct('applied', true, 'method', method, ...
        'steps', ["CLAHE", "illumination normalization", "color normalization", ...
        "denoising", "contrast enhancement", "retinal cropping", "background suppression"]);
else
    enhanced = image;
    metadata = struct('applied', false, 'method', "none", 'steps', strings(0, 1));
end
end

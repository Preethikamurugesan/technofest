function quality = assessQuality(image, config)
%ASSESSQUALITY Score RGB fundus image quality and produce recapture guidance.
if nargin < 2
    config = defaultConfig();
end
if isempty(image) || ndims(image) ~= 3 || size(image, 3) < 3
    error('retinal:InvalidImage', 'Image must be a non-empty RGB fundus image.');
end
image = im2double(image);
gray = 0.2989 * image(:, :, 1) + 0.5870 * image(:, :, 2) + 0.1140 * image(:, :, 3);
finitePixels = gray(isfinite(gray));
if isempty(finitePixels)
    error('retinal:InvalidImage', 'Image contains no finite pixels.');
end
brightness = mean(finitePixels);
contrast = std(finitePixels);
foregroundMask = gray > 0.03;
fieldOfView = nnz(foregroundMask) / numel(gray);
foregroundPixels = gray(foregroundMask);
if isempty(foregroundPixels)
    foregroundPixels = finitePixels;
end
laplacian = conv2(gray, [0 1 0; 1 -4 1; 0 1 0], 'valid');
focusScore = min(100, 100 * var(laplacian(:)) / 0.02);
blurScore = focusScore;
illuminationScore = 100 * max(0, 1 - std(foregroundPixels) / 0.30);
exposureScore = 100 * (1 - min(1, mean(gray(:) < 0.05) + mean(gray(:) > 0.98)));
fovScore = min(100, 100 * fieldOfView / config.quality.minFieldOfView);
retinalCoverage = fieldOfView;
coverageScore = fovScore;
artifactSeverity = mean(gray(:) > 0.98) + mean(gray(:) < 0.02) + glareFraction(image);
artifactScore = 100 * max(0, 1 - min(1, artifactSeverity * 4));
contrastScore = min(100, 100 * contrast / 0.25);
colorScore = colorQuality(image, foregroundMask);
cameraDegradationScore = min(100, 100 * min(size(gray)) / 512) * exposureScore / 100;
qualityScore = 0.18 * focusScore + 0.14 * illuminationScore + 0.12 * exposureScore + ...
    0.14 * fovScore + 0.10 * coverageScore + 0.10 * artifactScore + ...
    0.12 * contrastScore + 0.05 * colorScore + 0.05 * cameraDegradationScore;
qualityScore = max(0, min(100, qualityScore));
severe = brightness < config.quality.minBrightness || brightness > config.quality.maxBrightness || ...
    contrast < config.quality.minContrast || fieldOfView < 0.25 || focusScore < 15;
quality = struct('score', qualityScore / 100, 'qualityScore', qualityScore, ...
    'status', "AMBER", 'brightness', brightness, 'contrast', contrast, ...
    'focusScore', focusScore, 'blurScore', blurScore, 'illuminationScore', illuminationScore, ...
    'exposureScore', exposureScore, 'fieldOfView', fieldOfView, 'fieldOfViewScore', fovScore, ...
    'retinalCoverage', retinalCoverage, 'retinalCoverageScore', coverageScore, ...
    'artifactScore', artifactScore, 'artifactSeverity', 100 - artifactScore, ...
    'colorQualityScore', colorScore, 'cameraDegradationScore', cameraDegradationScore, ...
    'isSeverelyUngradable', severe, 'decision', "review");
if severe || qualityScore < config.quality.minScore * 100
    quality.status = "RED";
    quality.decision = "reject";
elseif qualityScore >= config.quality.targetScore * 100
    quality.status = "GREEN";
    quality.decision = "accept";
end
quality.reasons = string.empty(0, 1);
if focusScore < 55, quality.reasons(end + 1) = "Reduce motion and maintain focus."; end
if brightness < config.quality.minBrightness, quality.reasons(end + 1) = "Improve illumination."; end
if brightness > config.quality.maxBrightness, quality.reasons(end + 1) = "Avoid glare and overexposure."; end
if fieldOfView < config.quality.minFieldOfView, quality.reasons(end + 1) = "Center retina and move camera closer."; end
if artifactScore < 55, quality.reasons(end + 1) = "Avoid glare and lens artifacts."; end
if contrastScore < 45, quality.reasons(end + 1) = "Improve contrast and maintain focus."; end
if severe || quality.status == "RED"
    quality.feedback = "Image ungradable. Please recapture.";
else
    quality.feedback = "Borderline image. Enhancement required before review.";
end
end

function fraction = glareFraction(image)
fraction = mean(image(:, :, 1) > 0.98 & image(:, :, 2) > 0.98 & image(:, :, 3) > 0.98, 'all');
end

function score = colorQuality(image, mask)
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
if ~any(mask, 'all'), mask = true(size(mask)); end
ratio = mean(red(mask)) / max(mean(green(mask)), eps);
score = 100 * max(0, 1 - min(1, abs(ratio - 1.7) / 1.7));
end

function candidates = lesionCandidates(mask, evidence, type, minimumArea)
%LESIONCANDIDATES Convert full-resolution evidence into localized candidates.
if nargin < 4, minimumArea = 1; end
mask = logical(mask);
evidence = double(evidence);
if exist('bwareaopen', 'file') == 2
    mask = bwareaopen(mask, minimumArea);
end
if exist('bwconncomp', 'file') == 2
    components = bwconncomp(mask, 8);
    candidates = repmat(emptyCandidate(type), components.NumObjects, 1);
    for index = 1:components.NumObjects
        pixels = components.PixelIdxList{index};
        [row, column] = ind2sub(size(mask), pixels);
        weights = max(evidence(pixels), eps);
        candidates(index).locationXY = [sum(column .* weights) / sum(weights), sum(row .* weights) / sum(weights)];
        candidates(index).centerXY = round(candidates(index).locationXY);
        candidates(index).size = [max(column) - min(column) + 1, max(row) - min(row) + 1];
        candidates(index).area = numel(pixels);
        candidates(index).confidence = min(0.99, max(0.05, mean(weights)));
        candidates(index).mask = sparseMask(pixels, size(mask));
    end
else
    [row, column] = find(mask);
    candidates = repmat(emptyCandidate(type), numel(row), 1);
    for index = 1:numel(row)
        candidates(index).locationXY = [column(index), row(index)];
        candidates(index).centerXY = candidates(index).locationXY;
        candidates(index).size = [1 1];
        candidates(index).area = 1;
        candidates(index).confidence = min(0.99, max(0.05, evidence(row(index), column(index))));
        candidates(index).mask = sparseMask(sub2ind(size(mask), row(index), column(index)), size(mask));
    end
end
if numel(candidates) > 1
    [~, order] = sort([candidates.confidence], 'descend');
    candidates = candidates(order(1:min(25, numel(order))));
end
end

function candidate = emptyCandidate(type)
candidate = struct('type', type, 'locationXY', [0 0], 'centerXY', [0 0], ...
    'size', [0 0], 'area', 0, 'confidence', 0, 'mask', []);
end

function mask = sparseMask(pixels, imageSize)
mask = false(imageSize);
mask(pixels) = true;
end

function features = vesselFeatures(vesselMask, vesselProbability)
%VESSELFEATURES Calculate optional vessel morphology features.
vesselMask = logical(vesselMask);
features = struct();
features.vesselDensity = nnz(vesselMask) / numel(vesselMask);
features.vesselToBackgroundRatio = nnz(vesselMask) / max(nnz(~vesselMask), 1);
features.meanProbability = mean(vesselProbability(:));
features.vesselWidth = NaN;
features.tortuosity = NaN;
features.branching = NaN;
if exist('bwmorph', 'file') == 2
    skeleton = bwmorph(vesselMask, 'skel', Inf);
    features.vesselWidth = nnz(vesselMask) / max(nnz(skeleton), 1);
    endpoints = bwmorph(skeleton, 'endpoints');
    branchpoints = bwmorph(skeleton, 'branchpoints');
    features.branching = nnz(branchpoints) / max(nnz(skeleton), 1);
    [row, column] = find(skeleton);
    if numel(row) > 2
        pathLength = sum(sqrt(diff(row) .^ 2 + diff(column) .^ 2));
        chordLength = hypot(row(end) - row(1), column(end) - column(1));
        features.tortuosity = pathLength / max(chordLength, 1);
    end
end
end

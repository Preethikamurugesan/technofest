function validation = validateDatasetManifest(manifest)
%VALIDATEDATASETMANIFEST Check provenance, labels, splits, and external isolation.
requiredFields = ["dataset", "imagePath", "split"];
if istable(manifest)
    fields = string(manifest.Properties.VariableNames);
else
    fields = string(fieldnames(manifest));
end
missing = requiredFields(~ismember(requiredFields, fields));
if ~isempty(missing)
    error('retinal:ManifestSchema', 'Manifest is missing: %s', strjoin(missing, ', '));
end
registry = retinal.datasetRegistry();
if istable(manifest)
    datasetNames = string(manifest.dataset);
    splits = string(manifest.split);
    paths = string(manifest.imagePath);
    if ismember("label", fields), labels = manifest.label; else, labels = []; end
else
    datasetNames = string({manifest.dataset});
    splits = string({manifest.split});
    paths = string({manifest.imagePath});
    if ismember("label", fields), labels = [manifest.label]; else, labels = []; end
end
issues = strings(0, 1);
for index = 1:numel(datasetNames)
    match = find(strcmpi(string({registry.name}), datasetNames(index)), 1);
    if isempty(match)
        issues(end + 1) = "unknown dataset: " + datasetNames(index);
        continue
    end
    source = registry(match);
    if ~ismember(splits(index), source.allowedSplits)
        issues(end + 1) = "invalid split for " + datasetNames(index) + ": " + splits(index);
    end
    if source.externalOnly && splits(index) ~= "external-test"
        issues(end + 1) = "external-only dataset assigned to non-external split: " + datasetNames(index);
    end
    if strlength(paths(index)) == 0
        issues(end + 1) = "empty image path at row " + index;
    end
end
if ~isempty(labels)
    labeled = ~isnan(double(labels));
    for index = find(labeled(:))'
        match = find(strcmpi(string({registry.name}), datasetNames(index)), 1);
        if ~isempty(match) && ~isempty(registry(match).classes) && ~ismember(labels(index), registry(match).classes)
            issues(end + 1) = "label outside allowed class set at row " + index;
        end
    end
end
validation = struct('valid', isempty(issues), 'issues', issues, ...
    'rowCount', numel(datasetNames), 'externalRows', sum(splits == "external-test"));
if ~validation.valid
    error('retinal:InvalidDatasetManifest', '%s', strjoin(issues, '; '));
end
end

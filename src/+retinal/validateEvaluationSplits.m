function validation = validateEvaluationSplits(manifest)
%VALIDATEEVALUATIONSPLITS Enforce leakage-safe patient-level evaluation splits.
if ~istable(manifest), error('retinal:SplitManifestTableRequired', 'Manifest must be a table.'); end
required = ["dataset", "split", "patientId"];
fields = string(manifest.Properties.VariableNames);
missing = required(~ismember(required, fields));
if ~isempty(missing), error('retinal:SplitManifestSchema', 'Missing fields: %s', strjoin(missing, ', ')); end
splits = lower(string(manifest.split));
patientIds = string(manifest.patientId);
allowed = ["training", "validation", "internal-test", "external-test", "train", "test"];
issues = strings(0, 1);
if any(~ismember(splits, allowed)), issues(end + 1) = "unsupported split name"; end
if any(strlength(patientIds) == 0), issues(end + 1) = "patient-level IDs are required"; end
for index = 1:height(manifest)
    for other = index + 1:height(manifest)
        if patientIds(index) == patientIds(other) && splits(index) ~= splits(other)
            issues(end + 1) = "patient appears in multiple splits: " + patientIds(index);
        end
    end
end
if ~any(splits == "training") && ~any(splits == "train")
    issues(end + 1) = "training split is missing";
end
if ~any(splits == "validation")
    issues(end + 1) = "validation split is missing";
end
if ~any(splits == "internal-test") && ~any(splits == "test")
    issues(end + 1) = "internal test split is missing";
end
externalRows = splits == "external-test";
if any(externalRows & lower(string(manifest.dataset)) ~= "messidor-2")
    issues(end + 1) = "external-test must be reserved for the configured external dataset";
end
validation = struct('valid', isempty(issues), 'issues', unique(issues), ...
    'splitNames', unique(splits), 'patientLevel', true, 'externalRows', nnz(externalRows));
if ~validation.valid
    error('retinal:EvaluationSplitLeakage', '%s', strjoin(validation.issues, '; '));
end
end

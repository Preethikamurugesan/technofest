function manifest = createAptosManifest(imageDirectory, labelsCsv, outputCsv, splitSeed)
%CREATEAPTOSMANIFEST Create a stratified, leakage-aware APTOS manifest.
if nargin < 4, splitSeed = 20260822; end
if ~isfolder(imageDirectory), error('retinal:ImageDirectory', 'Image directory does not exist.'); end
if ~isfile(labelsCsv), error('retinal:LabelsCsv', 'APTOS labels CSV does not exist.'); end
labels = readtable(labelsCsv, TextType="string");
if ~all(ismember(["id_code", "diagnosis"], string(labels.Properties.VariableNames)))
    error('retinal:AptosSchema', 'APTOS labels CSV requires id_code and diagnosis columns.');
end
ids = string(labels.id_code); diagnosis = double(labels.diagnosis);
if any(~ismember(diagnosis, 0:4)), error('retinal:AptosLabels', 'Diagnosis values must be in 0:4.'); end
extensions = [".png", ".jpg", ".jpeg", ".tif", ".tiff"]; paths = strings(height(labels), 1);
for index = 1:height(labels)
    for extension = extensions
        candidate = fullfile(imageDirectory, ids(index) + extension);
        if isfile(candidate), paths(index) = string(candidate); break; end
    end
end
available = paths ~= "";
if ~any(available), error('retinal:AptosImages', 'No images matching APTOS id_code values were found.'); end
rng(splitSeed, "twister"); split = strings(nnz(available), 1); availableDiagnosis = diagnosis(available);
for grade = 0:4
    selected = find(availableDiagnosis == grade); selected = selected(randperm(numel(selected)));
    trainEnd = floor(0.70 * numel(selected)); validationEnd = floor(0.85 * numel(selected));
    split(selected(1:trainEnd)) = "train"; split(selected(trainEnd + 1:validationEnd)) = "validation"; split(selected(validationEnd + 1:end)) = "internal-test";
end
manifest = table(repmat("APTOS2019", nnz(available), 1), paths(available), ids(available), availableDiagnosis, split, false(nnz(available), 1), 'VariableNames', {'dataset', 'imagePath', 'patientId', 'label', 'split', 'locked'});
retinal.validateEvaluationSplits(manifest);
if nargin >= 3 && strlength(string(outputCsv)) > 0, writetable(manifest, outputCsv); end
end

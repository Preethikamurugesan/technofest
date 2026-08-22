function tests = testBackendOperation()
%TESTBACKENDOPERATION Contract tests for the MATLAB/Python integration boundary.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
tests = functiontests(localfunctions);
end

function testQualityOperationUsesJsonSafeContract(testCase)
path = fullfile(tempdir, 'retina-backend-operation.png');
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 64, 64);
imwrite(image, path);
result = retinal.runBackendOperation('quality', struct('image_path', path));
verifyTrue(testCase, isfield(result, 'quality_score'));
verifyFalse(testCase, result.is_validated_model);
delete(path);
end

function testGradeFailsWithoutValidatedClassifier(testCase)
path = fullfile(tempdir, 'retina-backend-grade.png');
imwrite(zeros(64, 64, 3), path);
verifyError(testCase, @() retinal.runBackendOperation('grade', struct('image_path', path)), ...
    'retinal:ModelUnavailable');
delete(path);
end

function testAptosManifestRequiresExpectedSchema(testCase)
directory = fullfile(tempdir, 'retina-empty-aptos');
if ~isfolder(directory), mkdir(directory); end
csvPath = fullfile(directory, 'labels.csv');
writetable(table("case-1", 0, 'VariableNames', {'id_code', 'diagnosis'}), csvPath);
verifyError(testCase, @() retinal.createAptosManifest(directory, csvPath, ""), 'retinal:AptosImages');
delete(csvPath); rmdir(directory);
end

function verification = verifyModelIntegrity(artifactPath, expectedSha256)
%VERIFYMODELINTEGRITY Verify a model artifact before loading it.
if nargin < 2 || strlength(string(expectedSha256)) == 0
    error('retinal:ModelHashRequired', 'Expected model SHA-256 is required.');
end
actual = retinal.fileSha256(artifactPath);
expected = lower(char(string(expectedSha256)));
if ~isempty(regexp(expected, '[^0-9a-f]', 'once')) || numel(expected) ~= 64
    error('retinal:ModelHashInvalid', 'Expected SHA-256 must be 64 hexadecimal characters.');
end
if ~strcmp(actual, expected)
    error('retinal:ModelIntegrityFailed', 'Model artifact hash does not match the trusted registry.');
end
verification = struct('verified', true, 'sha256', string(actual), ...
    'artifactPath', string(artifactPath), 'method', "SHA-256 trusted artifact verification");
end

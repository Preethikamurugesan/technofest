function digest = fileSha256(filePath)
%FILESHA256 Calculate a SHA-256 digest for an artifact or uploaded file.
if ~isfile(filePath), error('retinal:FileMissing', 'File does not exist.'); end
stream = java.io.FileInputStream(char(filePath));
cleanup = onCleanup(@() stream.close());
digester = java.security.MessageDigest.getInstance('SHA-256');
buffer = zeros(1, 8192, 'int8');
while true
    count = stream.read(buffer, 0, numel(buffer));
    if count < 0, break; end
    digester.update(buffer(1:count));
end
bytes = typecast(digester.digest(), 'uint8');
digest = lower(reshape(dec2hex(bytes, 2).', 1, []));
end

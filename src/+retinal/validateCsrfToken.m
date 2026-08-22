function valid = validateCsrfToken(requestToken, sessionToken, method)
%VALIDATECSRFTOKEN Require same-origin CSRF protection for state changes.
if nargin < 3, method = "POST"; end
method = upper(string(method));
if ismember(method, ["GET", "HEAD", "OPTIONS"])
    valid = true;
    return
end
if strlength(string(requestToken)) == 0 || ~strcmp(char(requestToken), char(sessionToken))
    error('retinal:CsrfRejected', 'CSRF token validation failed.');
end
valid = true;
end

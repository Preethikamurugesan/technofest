function session = validateSession(session, maxAgeSeconds)
%VALIDATESESSION Enforce server-issued, expiring session metadata.
if nargin < 2, maxAgeSeconds = 3600; end
required = {'subject', 'issuedAt', 'expiresAt', 'tokenId'};
if ~isstruct(session) || any(~isfield(session, required))
    error('retinal:InvalidSession', 'Session metadata is incomplete.');
end
nowTime = datetime('now', 'TimeZone', 'UTC');
if nowTime >= session.expiresAt || seconds(nowTime - session.issuedAt) > maxAgeSeconds
    error('retinal:SessionExpired', 'Session has expired.');
end
if strlength(string(session.subject)) == 0 || strlength(string(session.tokenId)) == 0
    error('retinal:InvalidSession', 'Session subject and token ID are required.');
end
session.valid = true;
session.checkedAt = nowTime;
end

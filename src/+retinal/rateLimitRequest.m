function decision = rateLimitRequest(subject, limit, windowSeconds)
%RATELIMITREQUEST Enforce a bounded per-subject request window.
if nargin < 2, limit = 60; end
if nargin < 3, windowSeconds = 60; end
if strlength(string(subject)) == 0 || limit <= 0 || windowSeconds <= 0
    error('retinal:RateLimitConfiguration', 'Subject, limit, and window must be valid.');
end
persistent buckets
if isempty(buckets), buckets = struct(); end
key = matlab.lang.makeValidName(char(string(subject)));
nowTime = posixtime(datetime('now', 'TimeZone', 'UTC'));
if ~isfield(buckets, key) || nowTime - buckets.(key).startedAt >= windowSeconds
    buckets.(key) = struct('startedAt', nowTime, 'count', 0);
end
if buckets.(key).count >= limit
    error('retinal:RateLimitExceeded', 'Request rate limit exceeded.');
end
buckets.(key).count = buckets.(key).count + 1;
decision = struct('allowed', true, 'remaining', limit - buckets.(key).count, ...
    'resetAt', datetime(buckets.(key).startedAt + windowSeconds, 'ConvertFrom', 'posixtime', 'TimeZone', 'UTC'));
end

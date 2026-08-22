function decision = authorizeScreening(identity, screening)
%AUTHORIZESCREENING Enforce backend permission and district scope for a case.
if nargin < 2, screening = struct(); end
decision = retinal.authorizeRequest(identity, "RUN_SCREENING", screening);
end

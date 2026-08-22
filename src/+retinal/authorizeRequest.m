function decision = authorizeRequest(identity, permission, resource)
%AUTHORIZEREQUEST Enforce RBAC from trusted OAuth 2.0/OIDC identity claims.
% Token signature, issuer, audience, expiry, and nonce validation belong to the
% organization's OIDC gateway. This service accepts only its verified claims.
if nargin < 3, resource = struct(); end
required = {'verified', 'issuer', 'audience', 'subject', 'roles'};
if ~isstruct(identity) || any(~isfield(identity, required))
    error('retinal:UntrustedIdentity', 'Authorization requires gateway-verified OIDC claims.');
end
if ~isequal(identity.verified, true) || strlength(string(identity.subject)) == 0
    error('retinal:UntrustedIdentity', 'Unverified or anonymous identities are denied.');
end
config = defaultConfig();
if ~any(string(identity.issuer) == string(config.security.oidcIssuer)) || ...
        ~any(string(identity.audience) == string(config.security.oidcAudience))
    error('retinal:InvalidOIDCClaims', 'OIDC issuer or audience is not trusted.');
end
if isfield(identity, 'expiresAt') && datetime('now', 'TimeZone', 'UTC') >= identity.expiresAt
    error('retinal:ExpiredIdentity', 'OIDC identity has expired.');
end
roles = upper(string(identity.roles));
allowedRoles = ["SUPER_ADMIN", "MODEL_ADMIN", "DISTRICT_ADMIN", "OPHTHALMOLOGIST", "PHC_OPERATOR"];
if any(~ismember(roles, allowedRoles))
    error('retinal:InvalidRole', 'Identity contains an unsupported role.');
end
if any(ismember(roles, ["SUPER_ADMIN", "MODEL_ADMIN", "DISTRICT_ADMIN", "OPHTHALMOLOGIST"])) && ...
        ~(isfield(identity, 'mfaVerified') && isequal(identity.mfaVerified, true))
    error('retinal:MFARequired', 'MFA is required for this privileged role.');
end
permission = upper(string(permission));
permissions = permissionMap();
allowed = false;
for index = 1:numel(roles)
    rolePermissions = permissions.(roles(index));
    if any(rolePermissions == permission), allowed = true; break; end
end
if ~allowed
    error('retinal:Forbidden', 'Role is not authorized for this operation.');
end
if isfield(resource, 'district') && isfield(identity, 'district') && ...
        any(roles == "DISTRICT_ADMIN") && string(resource.district) ~= string(identity.district)
    error('retinal:Forbidden', 'District administrator is outside the resource district.');
end
decision = struct('allowed', true, 'subject', string(identity.subject), ...
    'roles', roles, 'permission', permission, 'authentication', "OAuth 2.0 / OpenID Connect", ...
    'mfaVerified', isfield(identity, 'mfaVerified') && identity.mfaVerified);
end

function permissions = permissionMap()
permissions.SUPER_ADMIN = ["VIEW_ANALYTICS", "MANAGE_USERS", "MANAGE_FACILITIES", "MANAGE_MODELS", "RUN_SCREENING", "REVIEW_CASE", "EXPORT_REPORT"];
permissions.MODEL_ADMIN = ["VIEW_ANALYTICS", "MANAGE_MODELS", "RUN_SCREENING"];
permissions.DISTRICT_ADMIN = ["VIEW_ANALYTICS", "MANAGE_FACILITIES", "RUN_SCREENING", "REVIEW_CASE", "EXPORT_REPORT"];
permissions.OPHTHALMOLOGIST = ["RUN_SCREENING", "REVIEW_CASE", "EXPORT_REPORT"];
permissions.PHC_OPERATOR = ["RUN_SCREENING"];
end

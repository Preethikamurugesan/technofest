function response = runBackendOperationJson(operation, payloadJson)
%RUNBACKENDOPERATIONJSON JSON-only adapter for MATLAB Engine and Compiler SDK.
result = retinal.runBackendOperation(operation, payloadJson);
response = jsonencode(result);
end

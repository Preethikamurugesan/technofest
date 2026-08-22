"""Optional MATLAB Engine for Python adapter.

MATLAB is imported only at call time so the FastAPI service can start on hosts
without a MATLAB installation. The MATLAB process must run under a restricted
service identity that can read only the private image-storage directory.
"""
from __future__ import annotations

import json
import os
from pathlib import Path

from .client import MatlabUnavailable


class MatlabEngineClient:
    def __init__(self, source_root: str | None = None) -> None:
        self.source_root = source_root or os.getenv("MATLAB_SOURCE_ROOT", "")
        self._engine = None

    def _start(self):
        try:
            import matlab.engine
        except ImportError as exc:
            raise MatlabUnavailable("MATLAB Engine for Python is not installed for this interpreter.") from exc
        if not self.source_root or not Path(self.source_root).is_dir():
            raise MatlabUnavailable("MATLAB_SOURCE_ROOT must point to the repository containing src and config.")
        if self._engine is None:
            self._engine = matlab.engine.start_matlab()
            self._engine.addpath(self._engine.genpath(self.source_root), nargout=0)
        return self._engine

    def run(self, operation: str, payload: dict) -> dict:
        engine = self._start()
        try:
            response = engine.feval("retinal.runBackendOperationJson", operation, json.dumps(payload), nargout=1)
            result = json.loads(response)
        except Exception as exc:  # MATLAB errors are deliberately not exposed to API clients.
            raise MatlabUnavailable("MATLAB processing failed; inspect protected service logs.") from exc
        if result.get("is_validated_model") is not True:
            raise MatlabUnavailable("MATLAB result is experimental or unvalidated and cannot be used clinically.")
        return result

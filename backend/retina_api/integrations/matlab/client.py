"""Fail-closed MATLAB service boundary.

The adapter intentionally never synthesizes lesion or DR predictions. Configure a
validated MATLAB service endpoint before requesting those operations.
"""
from __future__ import annotations
import os
import httpx


class MatlabUnavailable(RuntimeError):
    pass


class MatlabClient:
    def __init__(self) -> None:
        self.mode = os.getenv("MATLAB_MODE", "mock").lower()
        self.url = os.getenv("MATLAB_SERVICE_URL", "").rstrip("/")

    async def run(self, operation: str, payload: dict) -> dict:
        if self.mode != "service" or not self.url:
            raise MatlabUnavailable("No validated MATLAB service is configured; mock mode cannot produce clinical output.")
        async with httpx.AsyncClient(timeout=120) as client:
            response = await client.post(f"{self.url}/{operation}", json=payload)
            response.raise_for_status()
            result = response.json()
        if result.get("is_mock") or "is_validated_model" not in result:
            raise MatlabUnavailable("MATLAB response did not attest to a validated model result.")
        return result

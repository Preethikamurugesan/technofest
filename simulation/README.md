# Simulation

Purpose: model district acquisition, bandwidth, processing, queue, and review capacity.

Inputs: annual patients, working days, patients/day, camera acquisition time, image size, network bandwidth, upload latency, AI processing time, recapture rate, referable rate, doctor review time, doctor count, and AI-server count.
Outputs: throughput, queue length, waiting time, processing utilization, ophthalmologist utilization, bandwidth utilization, bottleneck, staffing recommendation, and 100,000-patient target status.
Errors: require Simulink for model generation; report unavailable optional SimEvents capability.
Tests: model-generation smoke test when Simulink is available.
Documentation: `simulink/buildTelemedicineModel.m` and `README.md`.

Use `retinal.simulateTelemedicine` for a testable analytical capacity model and `retinal.compareTelemedicineScenarios` for baseline, low-bandwidth, and scaled district comparisons. The Simulink generator mirrors the same stages: Patients, Fundus Acquisition, Quality Failure/Recapture, Network Upload, AI Processing, Ophthalmologist Queue, Clinical Review, and Referral.

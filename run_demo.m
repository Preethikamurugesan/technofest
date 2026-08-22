function demonstration = run_demo()
%RUN_DEMO Run the complete synthetic telemedicine demonstration.
demonstration = retinal.runDemonstration();
disp(demonstration.result.report);
disp(demonstration.workload.scenarios(1));
end

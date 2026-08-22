# Validation

## Data partitions

Use separate patient-level partitions for `training`, `validation`, `internal-test`, and `external-test`. Lock internal and external test sets before endpoint analysis. Do not use external data for training, tuning, calibration, threshold selection, or model selection.

## Primary endpoint

Referable DR is Grade >= 2. Report sensitivity and specificity with 95% confidence intervals. Targets are sensitivity >90% and specificity >85%; never claim target attainment without measured locked-test results.

## Secondary endpoints

Report macro F1, quadratic weighted kappa, ROC-AUC, PR-AUC, confusion matrix, calibration, per-class performance, and sensitivity by image-quality stratum.

## Robustness

Evaluate locked internal-test images under blur, illumination variation, camera variation, compression, and low contrast. Keep condition-level results separate.

## Explainability

Ophthalmologists rate clinical relevance, lesion correspondence, AI verification, evidence understandability, and screening usefulness on a 1-5 scale. Report mean, median, and inter-rater agreement. Do not claim clinical usefulness before collecting real ratings.

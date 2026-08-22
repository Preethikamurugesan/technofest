# Dataset Layout

Do not commit downloaded datasets or patient-identifiable metadata. Obtain each dataset from its official source and follow its license and access terms.

Recommended local layout:

```text
data/
  APTOS2019/
    train/
    validation/
  IDRiD/
    images/
    annotations/
  DRIVE/
    images/
    vessel-masks/
  Messidor-2/
    external-test/
  manifest.csv
```

The manifest must preserve dataset provenance for every image:

Copy [manifest_template.csv](manifest_template.csv) to `manifest.csv`, replace the example rows with your locally downloaded files, and keep the dataset names and split values unchanged.

```text
dataset,imagePath,split,label
APTOS2019,APTOS2019/train/00001.png,train,0
IDRiD,IDRiD/images/IDRiD_01.jpg,validation,2
DRIVE,DRIVE/images/01_test.tif,test,
Messidor-2,Messidor-2/external-test/image_01.jpg,external-test,1
```

Use patient-level or subject-level partitioning where the source provides it. Never use Messidor-2 to fit preprocessing, thresholds, calibration, hyperparameters, or weights. Hold it out until final external evaluation.
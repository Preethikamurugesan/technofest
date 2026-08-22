"""Train a ResNet-50 CNN for diabetic retinopathy grading.

Works with the standard Kaggle DR datasets:
  - APTOS 2019 Blindness Detection  (train_images/ + train.csv: id_code,diagnosis)
  - EyePACS / DR detect             (same CSV layout)

CSV format (header required):
    id_code,diagnosis
    000c1434d841,2
    ...

Usage:
  python train.py --images-dir D:/data/aptos/train_images --labels-csv D:/data/aptos/train.csv
  python train.py --images-dir ... --labels-csv ... --epochs 12 --batch-size 16 --image-size 384

Outputs:
  models/dr_model.pt   (best checkpoint by validation quadratic-weighted kappa)
"""
from __future__ import annotations

import argparse
import csv
import random
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import torch
import torch.nn as nn
from PIL import Image
from torch.utils.data import DataLoader, Dataset, WeightedRandomSampler
from torchvision import transforms

LABELS = ["No DR", "Mild NPDR", "Moderate NPDR", "Severe NPDR", "Proliferative DR"]
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]


def set_seed(seed: int) -> None:
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)


def read_labels(csv_path: Path) -> list[tuple[str, int]]:
    rows: list[tuple[str, int]] = []
    with open(csv_path, newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        cols = {c.strip().lower(): c for c in (reader.fieldnames or [])}
        id_col = cols.get("id_code") or cols.get("image") or cols.get("image_id")
        dx_col = cols.get("diagnosis") or cols.get("label") or cols.get("level")
        if not id_col or not dx_col:
            raise SystemExit(f"CSV must have id + diagnosis columns; found {reader.fieldnames}")
        for row in reader:
            stem = row[id_col].strip()
            for ext in (".png", ".jpg", ".jpeg"):
                if (Path(stem).with_suffix(ext)).name and True:
                    break
            rows.append((stem, int(row[dx_col])))
    return rows


class FundusDataset(Dataset):
    def __init__(self, items: list[tuple[Path, int]], size: int, train: bool) -> None:
        self.items = items
        self.size = size
        self.train = train

    def __len__(self) -> int:
        return len(self.items)

    def _open(self, path: Path) -> Image.Image:
        img = Image.open(path).convert("RGB")
        return img

    def __getitem__(self, idx: int):
        path, label = self.items[idx]
        img = self._open(path)
        if self.train:
            t = transforms.Compose(
                [
                    transforms.RandomResizedCrop(self.size, scale=(0.8, 1.0)),
                    transforms.RandomHorizontalFlip(),
                    transforms.RandomVerticalFlip(),
                    transforms.RandomRotation(20),
                    transforms.ColorJitter(brightness=0.25, contrast=0.25, saturation=0.15),
                    transforms.ToTensor(),
                    transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
                ]
            )
        else:
            t = transforms.Compose(
                [
                    transforms.Resize((self.size, self.size)),
                    transforms.ToTensor(),
                    transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
                ]
            )
        return t(img), label


def stratified_split(items: list[tuple[Path, int]], val_frac: float, seed: int):
    by_class: dict[int, list] = {}
    for it in items:
        by_class.setdefault(it[1], []).append(it)
    rng = random.Random(seed)
    train, val = [], []
    for _, group in sorted(by_class.items()):
        rng.shuffle(group)
        cut = max(1, int(len(group) * val_frac))
        val += group[:cut]
        train += group[cut:]
    return train, val


def quadratic_weighted_kappa(y_true: np.ndarray, y_pred: np.ndarray) -> float:
    """QWK without sklearn."""
    labels = np.unique(np.concatenate([y_true, y_pred]))
    n = labels.max() + 1
    O = np.zeros((n, n), dtype=np.float64)
    for t, p in zip(y_true, y_pred):
        O[t, p] += 1
    w = np.zeros((n, n), dtype=np.float64)
    for i in range(n):
        for j in range(n):
            w[i, j] = ((i - j) ** 2) / max(1, (n - 1) ** 2)
    E = np.outer(O.sum(1), O.sum(0)) / max(1e-9, O.sum())
    num = float((w * O).sum())
    den = float((w * E).sum())
    return 1.0 - num / max(den, 1e-9)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--images-dir", required=True)
    ap.add_argument("--labels-csv", required=True)
    ap.add_argument("--epochs", type=int, default=10)
    ap.add_argument("--batch-size", type=int, default=16)
    ap.add_argument("--lr", type=float, default=3e-4)
    ap.add_argument("--image-size", type=int, default=224)
    ap.add_argument("--val-frac", type=float, default=0.15)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", default=str(Path(__file__).parent / "models" / "dr_model.pt"))
    args = ap.parse_args()

    set_seed(args.seed)
    images_dir = Path(args.images_dir)
    rows = read_labels(Path(args.labels_csv))
    items: list[tuple[Path, int]] = []
    missing = 0
    for stem, label in rows:
        found = next(
            (images_dir / f"{stem}{ext}" for ext in (".png", ".jpg", ".jpeg") if (images_dir / f"{stem}{ext}").exists()),
            None,
        )
        if found is None:
            missing += 1
            continue
        items.append((found, label))
    print(f"Dataset: {len(items)} images ({missing} listed but missing), classes={sorted({l for _, l in items})}")

    train_items, val_items = stratified_split(items, args.val_frac, args.seed)
    counts = np.bincount([l for _, l in train_items], minlength=5).astype(np.float64)
    weights = [1.0 / counts[l] for _, l in train_items]
    sampler = WeightedRandomSampler(weights, num_samples=len(train_items), replacement=True)

    train_ds = FundusDataset(train_items, args.image_size, train=True)
    val_ds = FundusDataset(val_items, args.image_size, train=False)
    train_loader = DataLoader(train_ds, batch_size=args.batch_size, sampler=sampler,
                              num_workers=0, pin_memory=False)
    val_loader = DataLoader(val_ds, batch_size=args.batch_size, shuffle=False, num_workers=0)

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    print(f"Device: {device}")
    from torchvision import models as tvm

    model = tvm.resnet50(weights=tvm.ResNet50_Weights.IMAGENET1K_V2)
    model.fc = nn.Linear(model.fc.in_features, 5)
    model.to(device)

    criterion = nn.CrossEntropyLoss(label_smoothing=0.05)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.lr, weight_decay=1e-4)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=args.epochs)

    best_kappa = -1.0
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    for epoch in range(1, args.epochs + 1):
        model.train()
        running_loss, seen = 0.0, 0
        t0 = time.time()
        for x, y in train_loader:
            x, y = x.to(device), y.to(device)
            optimizer.zero_grad()
            loss = criterion(model(x), y)
            loss.backward()
            optimizer.step()
            running_loss += loss.item() * y.size(0)
            seen += y.size(0)
        scheduler.step()

        model.eval()
        ys, ps = [], []
        with torch.no_grad():
            for x, y in val_loader:
                pred = model(x.to(device)).argmax(1).cpu().numpy()
                ys.append(y.numpy())
                ps.append(pred)
        if ys:
            y_true = np.concatenate(ys)
            y_pred = np.concatenate(ps)
            kappa = quadratic_weighted_kappa(y_true, y_pred)
            acc = float((y_true == y_pred).mean())
        else:
            kappa, acc = 0.0, 0.0

        print(f"epoch {epoch:02d}/{args.epochs} loss={running_loss / max(seen, 1):.4f} "
              f"val_acc={acc:.4f} val_qwk={kappa:.4f} ({time.time() - t0:.0f}s)")

        if kappa > best_kappa:
            best_kappa = kappa
            torch.save(
                {
                    "state_dict": model.state_dict(),
                    "arch": "resnet50",
                    "image_size": args.image_size,
                    "preprocess": "standard",
                    "classes": LABELS,
                    "version": f"aptos-e{epoch}-qwk{best_kappa:.3f}",
                    "val_qwk": round(best_kappa, 4),
                    "trained_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
                },
                out_path,
            )
            print(f"  saved new best -> {out_path}")

    print(f"
Training complete. Best validation QWK: {best_kappa:.4f}")
    print(f"Best checkpoint: {out_path}")
    print("Restart the AI service to load it.")


if __name__ == "__main__":
    main()
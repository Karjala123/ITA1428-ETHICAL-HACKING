# Fill results.csv, then run: python3 score.py   (needs matplotlib)
import csv
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
rows = list(csv.DictReader(open("results.csv")))
gt = [r for r in rows if r["id"].startswith("GT-")]
fp = next(r for r in rows if r["id"] == "FALSE_POSITIVES")
names = ["manual", "checklist", "automated"]
det, fpr = [], []
for n in names:
    if any(r[n].strip().upper() not in ("Y", "N") for r in gt) or not fp[n].strip().isdigit():
        raise SystemExit(f"Fill every cell in column '{n}' first.")
    found = sum(r[n].strip().upper() == "Y" for r in gt)
    false = int(fp[n])
    det.append(100 * found / len(gt))
    fpr.append(100 * false / (found + false) if found + false else 0)
    print(f"{n:10} found {found}/{len(gt)} = {det[-1]:.1f}%   false-positive rate = {fpr[-1]:.1f}%")
x = range(3)
plt.bar([i - 0.2 for i in x], det, 0.4, label="Detection %")
plt.bar([i + 0.2 for i in x], fpr, 0.4, label="False-positive %")
plt.xticks(list(x), names); plt.ylim(0, 110); plt.legend(); plt.savefig("results.png", dpi=200)

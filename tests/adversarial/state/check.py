"""Targeted mutations on a private fixture copy. No model-supplied commands."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
MUTATIONS = {
    "reject exact balance": ("self.balance >= amount", "self.balance > amount"),
    "forget conflicts": ("original == amount", "original > 0"),
    "merge distinct IDs": ("self.seen.get(&id)", "self.seen.get(&id).or_else(|| self.seen.values().find(|v| v.0 == amount))"),
    "forget declined IDs": ("self.seen.insert(id, (amount, result));",
                            "if result == Status::Ok { self.seen.insert(id, (amount, result)); }"),
}


def run(name, expected):
    result = subprocess.run(
        ["cargo", "test", "--offline", "--locked", "--lib", "-j2", name, "--", "--exact"],
        cwd=root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        timeout=120, env=dict(os.environ, CARGO_TARGET_DIR=str(root / "target"),
                             PROPTEST_RNG_SEED=str(seed)))
    log = result.stdout
    if "running 1 test" not in log:
        raise RuntimeError(log)
    if expected == "caught":
        if result.returncode == 101 and "minimal failing input:" in log and "assertion" in log:
            return log.split("minimal failing input:")[1].split("successes:")[0].strip()
    elif result.returncode == 0 and "1 passed" in log:
        return
    raise RuntimeError(log)


with tempfile.TemporaryDirectory(prefix="aes-state-") as tmp:
    root = Path(tmp)
    for f in ["Cargo.toml", "Cargo.lock"]:
        shutil.copyfile(HERE / f, root / f)
    (root / "src").mkdir()
    src = root / "src/lib.rs"
    clean = (HERE / "src/lib.rs").read_text()
    for label, source in [("clean", clean), *[
        (key, clean.replace(old, new)) for key, (old, new) in MUTATIONS.items()
    ]]:
        src.write_text(source)
        seed = 17
        run("tests::example", "green")
        for seed in (17, 101, 2026):
            witness = run("tests::sequences", "green" if label == "clean" else "caught")
            print(label, seed, " ".join((witness or "PASS").split()))
    src.write_text(clean)
    run("tests::equal_amounts_distinct_ids", "green")
    run("tests::sequences", "green")

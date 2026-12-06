#!/usr/bin/env python3
"""按 assets/hq_manifest.json 下载 CC0 高精模型（Poly Haven）到 models/hq/。

- 并发下载，带重试与大小校验（已存在且大小一致则跳过）
- 用法: python3 tools/fetch_assets.py [--jobs 8]
"""
import json
import os
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST = os.path.join(ROOT, "assets", "hq_manifest.json")
UA = {"User-Agent": "Mozilla/5.0 (asset-fetcher)"}


def download(url: str, out: str, size: int, retries: int = 6) -> bool:
    if os.path.exists(out) and os.path.getsize(out) == size:
        return True
    os.makedirs(os.path.dirname(out), exist_ok=True)
    tmp = out + ".part"
    for attempt in range(retries):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
            if os.path.getsize(tmp) == size:
                os.replace(tmp, out)
                return True
            os.remove(tmp)
        except Exception as exc:  # noqa: BLE001
            print(f"  retry {attempt + 1}/{retries} {url}: {exc}", flush=True)
            if os.path.exists(tmp):
                os.remove(tmp)
            time.sleep(1.5 * (attempt + 1))
    return False


def main() -> int:
    jobs = 8
    if "--jobs" in sys.argv:
        jobs = int(sys.argv[sys.argv.index("--jobs") + 1])

    data = json.load(open(MANIFEST, encoding="utf-8"))
    base = os.path.join(ROOT, data["base_dir"])
    tasks = []
    for model, info in sorted(data["models"].items()):
        for f in info["files"]:
            tasks.append((model, f["url"], os.path.join(base, model, f["path"]), f["size"]))

    total = sum(t[3] for t in tasks)
    print(f"assets: {len(data['models'])} models, {len(tasks)} files, {total / 1048576:.0f} MB", flush=True)

    done = 0
    got_bytes = 0
    failed = []
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        futs = {pool.submit(download, u, p, s): (m, p) for m, u, p, s in tasks}
        for fut in as_completed(futs):
            model, path = futs[fut]
            done += 1
            if fut.result():
                got_bytes += os.path.getsize(path)
            else:
                failed.append(path)
            if done % 20 == 0 or done == len(tasks):
                print(f"  {done}/{len(tasks)} files, {got_bytes / 1048576:.0f} MB", flush=True)

    if failed:
        print("FAILED:", *failed, sep="\n  ", flush=True)
        return 1
    print("ALL ASSETS READY", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

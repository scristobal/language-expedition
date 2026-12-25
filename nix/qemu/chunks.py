"""chunks.py <file> <folder> <name> <MB>: cuts a file into compressed pieces.

Writes <folder>/<name>.json with the size and the pieces in order, and each piece
once, as <folder>/parts/<hash>.zst. Pieces with only zeros are null.
"""
import concurrent.futures, hashlib, json, os, subprocess, sys

source, folder, name, megabytes = sys.argv[1:]
step = int(megabytes) << 20
os.makedirs(folder + "/parts", exist_ok=True)


def piece(at):
    with open(source, "rb") as f:
        f.seek(at)
        data = f.read(step)
    if not any(data):
        return None
    key = hashlib.sha256(data).hexdigest()[:24]
    path = f"{folder}/parts/{key}.zst"
    if not os.path.exists(path):
        packed = subprocess.run(["zstd", "-q", "-15", "--no-check"], input=data, capture_output=True, check=True).stdout
        temporary = f"{path}.{at}"
        with open(temporary, "wb") as f:
            f.write(packed)
        os.replace(temporary, path)
    return key


size = os.path.getsize(source)
with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("NIX_BUILD_CORES") or 0) or os.cpu_count()) as pool:
    parts = list(pool.map(piece, range(0, size, step)))
packed = sum(os.path.getsize(f"{folder}/parts/{k}.zst") for k in {k for k in parts if k})
with open(f"{folder}/{name}.json", "w") as f:
    json.dump({"size": size, "step": step, "packed": packed, "parts": parts}, f, separators=(",", ":"))
print(f"{name}: {size / 1e6:.0f} MB, {packed / 1e6:.0f} MB compressed in {len(parts)} pieces")

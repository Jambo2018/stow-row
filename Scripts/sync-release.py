"""Publish links for an already uploaded tag. The checksum must be from that GitHub release."""
import json
import re
import sys
from pathlib import Path


def sync(tag, checksums):
    if not re.fullmatch(r"v(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){2}", tag):
        raise ValueError("Use a vX.Y.Z release")
    version = tag[1:]
    archive = f"StowRow-{tag}-macos-arm64.zip"
    digest, name = checksums.split()
    if name != archive or not re.fullmatch(r"[a-f0-9]{64}", digest):
        raise ValueError("SHA256SUMS does not describe this archive")
    feed = Path("docs/update.json")
    old = json.loads(feed.read_text())
    if tuple(map(int, version.split("."))) < tuple(map(int, old["version"].split("."))):
        raise ValueError("Refusing to roll back the feed")

    root = "https://github.com/Jambo2018/stow-row/releases"
    release = dict(version=version, download=f"{root}/download/{tag}/{archive}",
                   release=f"{root}/tag/{tag}", sha256=digest)
    changes = {}
    for file in ("README.md", "README.zh-CN.md", "docs/index.html", "docs/en/index.html"):
        path = Path(file)
        data = path.read_text()
        for key in ("download", "release"):
            if old[key] not in data:
                raise ValueError(f"Out-of-sync {key} in {file}")
            data = data.replace(old[key], release[key])
        data = data.replace('"softwareVersion":"' + old["version"] + '"', '"softwareVersion":"' + version + '"')
        data = re.sub(r'(<!--release-->)v\d+\.\d+\.\d+', r'\g<1>' + tag, data)
        data = re.sub(r'(\[(?:Download |下载 |下载适用于 Apple 芯片的 )(?:StowRow )?)v\d+\.\d+\.\d+', r'\g<1>' + tag, data)
        changes[path] = data
    cask = Path("Casks/stowrow.rb")
    data = cask.read_text()
    for key in ("version", "sha256"):
        data = data.replace(f'{key} "{old[key]}"', f'{key} "{release[key]}"')
    changes[cask] = data.replace("StowRow-macos-arm64.zip", "StowRow-v#{version}-macos-arm64.zip")
    changes[feed] = json.dumps(release, indent=2) + "\n"
    for path, text in changes.items():
        path.write_text(text)


if __name__ == "__main__":
    sync(sys.argv[1], Path(sys.argv[2]).read_text())

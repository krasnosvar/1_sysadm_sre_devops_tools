#!/usr/bin/env python3
"""Check or update pinned x86_64 CLI versions and SHA-256 hashes in tools.lock.

Uses only the Python standard library and verifies digests from official
upstream release checksum assets (or immutable tagged commits).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

DEFAULT_LOCKFILE = Path(__file__).resolve().parent / "tools.lock"
USER_AGENT = "sysadm-sre-tools-lock-updater/1.0"

# (name, source_kind, repo_or_url, sum_asset_tpl, bin_asset_tpl, fmt, member_tpl)
SPECS: list[tuple[str, str, str, str, str, str, str]] = [
    (
        "kubectl",
        "k8s",
        "https://dl.k8s.io/release",
        "kubectl.sha256",
        "kubectl",
        "raw",
        "kubectl",
    ),
    (
        "terragrunt",
        "gh_sums",
        "gruntwork-io/terragrunt",
        "SHA256SUMS",
        "terragrunt_linux_amd64",
        "raw",
        "terragrunt",
    ),
    (
        "tflint",
        "gh_sums",
        "terraform-linters/tflint",
        "checksums.txt",
        "tflint_linux_amd64.zip",
        "zip",
        "tflint",
    ),
    (
        "stern",
        "gh_sums",
        "stern/stern",
        "checksums.txt",
        "stern_{V}_linux_amd64.tar.gz",
        "targz",
        "stern",
    ),
    (
        "dive",
        "gh_sums",
        "wagoodman/dive",
        "dive_{V}_checksums.txt",
        "dive_{V}_linux_amd64.tar.gz",
        "targz",
        "dive",
    ),
    (
        "lazydocker",
        "gh_sums",
        "jesseduffield/lazydocker",
        "checksums.txt",
        "lazydocker_{V}_Linux_x86_64.tar.gz",
        "targz",
        "lazydocker",
    ),
    (
        "kind",
        "gh_single_sha",
        "kubernetes-sigs/kind",
        "kind-linux-amd64.sha256sum",
        "kind-linux-amd64",
        "raw",
        "kind",
    ),
    (
        "krew",
        "gh_single_sha",
        "kubernetes-sigs/krew",
        "krew-linux_amd64.tar.gz.sha256",
        "krew-linux_amd64.tar.gz",
        "targz",
        "./krew-linux_amd64",
    ),
    (
        "kubectl-node_shell",
        "gh_tag_raw",
        "kvaps/kubectl-node-shell",
        "",
        "kubectl-node_shell",
        "raw",
        "kubectl-node_shell",
    ),
    (
        "kops",
        "gh_single_sha",
        "kubernetes/kops",
        "kops-linux-amd64.sha256",
        "kops-linux-amd64",
        "raw",
        "kops",
    ),
    (
        "aws-iam-authenticator",
        "gh_sums",
        "kubernetes-sigs/aws-iam-authenticator",
        "authenticator_{V}_checksums.txt",
        "aws-iam-authenticator_{V}_linux_amd64",
        "raw",
        "aws-iam-authenticator",
    ),
    (
        "sops",
        "gh_sums",
        "getsops/sops",
        "sops-{TAG}.checksums.txt",
        "sops-{TAG}.linux.amd64",
        "raw",
        "sops",
    ),
    (
        "helmfile",
        "gh_sums",
        "helmfile/helmfile",
        "helmfile_{V}_checksums.txt",
        "helmfile_{V}_linux_amd64.tar.gz",
        "targz",
        "helmfile",
    ),
    (
        "istioctl",
        "gh_single_sha",
        "istio/istio",
        "istioctl-{V}-linux-amd64.tar.gz.sha256",
        "istioctl-{V}-linux-amd64.tar.gz",
        "targz",
        "istioctl",
    ),
    (
        "grpcurl",
        "gh_sums",
        "fullstorydev/grpcurl",
        "grpcurl_{V}_checksums.txt",
        "grpcurl_{V}_linux_x86_64.tar.gz",
        "targz",
        "grpcurl",
    ),
    (
        "k6",
        "gh_sums",
        "grafana/k6",
        "k6-{TAG}-checksums.txt",
        "k6-{TAG}-linux-amd64.tar.gz",
        "targz",
        "k6-{TAG}-linux-amd64/k6",
    ),
]


def http_get_bytes(url: str) -> bytes:
    headers = {"User-Agent": USER_AGENT}
    token = os.environ.get("GITHUB_TOKEN")
    if token and ("api.github.com" in url or "github.com" in url):
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=25) as resp:
        return resp.read()


def parse_checksum_manifest(text: str) -> dict[str, str]:
    mapping: dict[str, str] = {}
    for raw in text.splitlines():
        match = re.match(r"^([0-9a-fA-F]{64})\s+\*?(.+)$", raw.strip())
        if match:
            filename = match.group(2).strip().lstrip("./")
            mapping[filename] = match.group(1).lower()
    return mapping


def resolve_latest_entry(
    spec: tuple[str, str, str, str, str, str, str],
) -> tuple[str, str, str, str, str, str]:
    name, kind, target, sum_tpl, bin_tpl, fmt, member_tpl = spec

    if kind == "k8s":
        tag = http_get_bytes(f"{target}/stable.txt").decode().strip()
        url = f"{target}/{tag}/bin/linux/amd64/{bin_tpl}"
        sha = (
            http_get_bytes(f"{target}/{tag}/bin/linux/amd64/{sum_tpl}")
            .decode()
            .strip()
            .split()[0]
            .lower()
        )
        return name, tag, fmt, member_tpl, url, sha

    if kind == "gh_tag_raw":
        tags = json.loads(
            http_get_bytes(f"https://api.github.com/repos/{target}/tags").decode()
        )
        tag = tags[0]["name"]
        commit = tags[0]["commit"]["sha"]
        url = f"https://raw.githubusercontent.com/{target}/{commit}/{bin_tpl}"
        sha = hashlib.sha256(http_get_bytes(url)).hexdigest()
        return name, tag, fmt, member_tpl, url, sha

    release = json.loads(
        http_get_bytes(
            f"https://api.github.com/repos/{target}/releases/latest"
        ).decode()
    )
    tag = release["tag_name"]
    ver = tag.lstrip("v")
    assets = {
        asset["name"]: asset["browser_download_url"]
        for asset in release.get("assets", [])
    }
    bin_name = bin_tpl.format(V=ver, TAG=tag)
    sum_name = sum_tpl.format(V=ver, TAG=tag)
    member = member_tpl.format(V=ver, TAG=tag)
    url = assets[bin_name]

    if kind == "gh_single_sha":
        sha = (
            http_get_bytes(assets[sum_name])
            .decode()
            .strip()
            .split()[0]
            .lower()
        )
    elif kind == "gh_sums":
        sums = parse_checksum_manifest(
            http_get_bytes(assets[sum_name]).decode()
        )
        sha = sums[bin_name]
    else:
        raise ValueError(f"Unsupported spec kind: {kind}")

    if not re.fullmatch(r"[0-9a-f]{64}", sha):
        raise ValueError(f"Invalid SHA-256 resolved for {name}: {sha}")
    return name, tag, fmt, member, url, sha


def read_current_lock(lockfile: Path) -> tuple[list[str], dict[str, tuple[str, ...]]]:
    comments: list[str] = []
    entries: dict[str, tuple[str, ...]] = {}
    for line in lockfile.read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            comments.append(line)
            continue
        parts = tuple(line.split("|"))
        if len(parts) != 6:
            raise ValueError(f"Malformed line in {lockfile}: {line}")
        entries[parts[0]] = parts
    return comments, entries


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Check or update pinned x86_64 CLI hashes in tools.lock."
    )
    parser.add_argument(
        "--lockfile",
        type=Path,
        default=DEFAULT_LOCKFILE,
        help="Path to tools.lock (default: %(default)s)",
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Write updated versions and SHA-256 digests to tools.lock",
    )
    args = parser.parse_args()

    comments, current = read_current_lock(args.lockfile)
    updated_rows: list[str] = []
    drifted = 0

    for spec in SPECS:
        resolved = resolve_latest_entry(spec)
        name = resolved[0]
        old = current.get(name)
        if old != resolved:
            drifted += 1
            old_ver = old[1] if old else "missing"
            print(f"UPDATE: {name}: {old_ver} -> {resolved[1]} ({resolved[5][:12]}...)")
        else:
            print(f"OK:     {name} ({resolved[1]})")
        updated_rows.append("|".join(resolved))

    if drifted == 0:
        print("All locked CLI tools match latest upstream releases.")
        return 0

    if not args.apply:
        print(
            f"{drifted} update(s) available. Re-run with --apply to write "
            f"{args.lockfile}."
        )
        return 1

    header = "\n".join(comments).rstrip()
    args.lockfile.write_text(
        f"{header}\n\n" + "\n".join(updated_rows) + "\n",
        encoding="utf-8",
    )
    print(f"Updated {drifted} entry/entries in {args.lockfile}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

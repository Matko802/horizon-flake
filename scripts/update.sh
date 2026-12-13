#!/usr/bin/env bash
set -euo pipefail

upstream_repo="horizon-rust/horizon"
asset="horizon-launcher-linux-x86_64.AppImage"
token="${GH_TOKEN:-${GITHUB_TOKEN:-}}"

usage() {
  echo "usage: $0 [--check] [--repo-root DIR]" >&2
  exit 2
}

check=0
root="${HORIZON_REPO_ROOT:-$PWD}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --check) check=1; shift ;;
    --repo-root)
      [ "$#" -ge 2 ] || usage
      root="$2"
      shift 2
      ;;
    *) usage ;;
  esac
done

[ -f "${root}/sources.nix" ] || {
  echo "no sources.nix in ${root}; run from the repo or pass --repo-root" >&2
  exit 1
}

cd "${root}"

auth=()
if [ -n "${token}" ]; then
  auth=(-H "Authorization: Bearer ${token}")
fi

releases="$(curl -fsSL "${auth[@]}" \
  -H 'Accept: application/vnd.github+json' \
  "https://api.github.com/repos/${upstream_repo}/releases?per_page=100")"

release_info="$(
  python3 -c '
import json, sys
asset_name = sys.argv[1]
for release in json.load(sys.stdin):
    if release.get("draft") or release.get("prerelease"):
        continue
    if not release.get("tag_name", "").startswith("launcher@"):
        continue
    asset = next((a for a in release.get("assets", []) if a.get("name") == asset_name), None)
    if asset is None:
        continue
    print(release["tag_name"], (release.get("published_at") or "")[:10], asset.get("digest") or "")
    break
' "${asset}" <<<"${releases}"
)"

tag=""
published=""
digest=""
if [ -n "${release_info}" ]; then
  read -r tag published digest <<<"${release_info}"
fi

if [ -z "${tag}" ]; then
  echo "no launcher release with ${asset} found" >&2
  exit 1
fi

version="${tag#launcher@}"
encoded_tag="$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "${tag}")"
url="https://github.com/${upstream_repo}/releases/download/${encoded_tag}/${asset}"

if [ -n "${digest}" ]; then
  hash="${digest}"
else
  echo "release has no digest, prefetching ${url}" >&2
  hash="$(nix store prefetch-file --json --name "${asset}" "${url}" \
    | python3 -c 'import json, sys; print(json.load(sys.stdin)["hash"])')"
fi

case "${hash}" in
  sha256:*) hex="${hash#sha256:}" ;;
  sha256-*)
    hex="$(python3 -c 'import base64, sys; print(base64.b64decode(sys.argv[1].split("-", 1)[1]).hex())' "${hash}")"
    ;;
  *)
    echo "unsupported hash format: ${hash}" >&2
    exit 1
    ;;
esac
hash="sha256:${hex}"

current_version="$(sed -n 's/^  version = "\(.*\)";$/\1/p' sources.nix)"
current_url="$(sed -n 's/^  url = "\(.*\)";$/\1/p' sources.nix)"
current_hash="$(sed -n 's/^  hash = "\(.*\)";$/\1/p' sources.nix)"

if [ "${version}" = "${current_version}" ] && [ "${url}" = "${current_url}" ] && [ "${hash}" = "${current_hash}" ]; then
  echo "sources.nix is already at ${version} (${hash})"
  exit 0
fi

if [ "${check}" -eq 1 ]; then
  echo "sources.nix is stale: ${current_version} (${current_hash}) -> ${version} (${hash})" >&2
  exit 1
fi

cat > sources.nix <<EOF
{
  version = "${version}";
  url = "${url}";
  hash = "${hash}";
}
EOF

echo "updated sources.nix to ${version} (${hash})"

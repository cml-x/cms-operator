#!/usr/bin/env bash
# Takes from a commit of the operator what the chart cannot write itself: its CRDs and the role
# controller-gen derives from its code. Then sets appVersion to that commit's image tag.
#
#   scripts/sync-from-operator.sh <operator repository> [image tag]
#
# The image tag defaults to the commit's 8-character short sha, the tag the operator's pipeline
# gives the image of a commit that has no git tag. Run `make manifests` in the operator first.
set -euo pipefail

operator="${1:?usage: $0 <operator repository> [image tag]}"
chart="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tag="${2:-$(git -C "$operator" rev-parse --short=8 HEAD)}"

if [[ -n "$(git -C "$operator" status --porcelain -- config/crd config/rbac/role.yaml)" ]]; then
  echo "the CRDs or the role of $operator have uncommitted changes: commit them first" >&2
  exit 1
fi

rm -f "$chart"/files/crds/*.yaml
mkdir -p "$chart/files/crds"
cp "$operator"/config/crd/bases/*.yaml "$chart/files/crds/"
cp "$operator/config/rbac/role.yaml" "$chart/files/manager-role.yaml"
sed -i "s/^appVersion: .*/appVersion: \"$tag\"/" "$chart/Chart.yaml"

echo "files/ taken from $(git -C "$operator" rev-parse --short=8 HEAD), appVersion $tag"
echo "bump version in Chart.yaml before tagging a release"

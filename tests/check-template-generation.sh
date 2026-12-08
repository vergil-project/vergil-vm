#!/usr/bin/env bash
# tests/test_template_generation.sh — Assert templates/agent.yaml is the
# current output of scripts/build-template.sh (skel + provision/*.sh).
# HOST-side (no Lima): deliberately NOT named test_*.sh so run-tests.sh does
# not pipe it into a guest. Runs in CI and locally.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${HERE}/.." && pwd)"
if "${REPO_ROOT}/scripts/build-template.sh" --check; then
  echo "PASS: templates/agent.yaml is up to date with the skeleton and provision scripts"
else
  echo "FAIL: templates/agent.yaml is stale — run scripts/build-template.sh and commit the result" >&2
  exit 1
fi

# The Lima template installs the forgejo-cli client (fj) and carries no network
# entry for the shared forge network: `vrg-vm` adds that for a forge identity only
# (vergil-project/vergil-tooling#5694), so the template stays network-neutral.
TEMPLATE="${REPO_ROOT}/templates/agent.yaml"
grep -Eq '^[[:space:]]*# vergil-fj-install$' "${TEMPLATE}" \
  || { echo "FAIL: templates/agent.yaml has no fj install (the '# vergil-fj-install' entry)" >&2; exit 1; }
grep -q 'forgejo-cli-aarch64-linux\.tar\.gz' "${TEMPLATE}" \
  || { echo "FAIL: templates/agent.yaml does not install the forgejo-cli arm64 release" >&2; exit 1; }
if grep -Eq '^[[:space:]]*(networks:|- lima:|vzNAT|socketVMNet)' "${TEMPLATE}"; then
  echo "FAIL: templates/agent.yaml names a network; the shared network is added by vrg-vm for a forge identity only" >&2
  exit 1
fi
echo "PASS: templates/agent.yaml installs fj and has no networks: entry"

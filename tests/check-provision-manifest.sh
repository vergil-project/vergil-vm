#!/usr/bin/env bash
# tests/check-provision-manifest.sh — Validate every templates/provision/*.sh has a
# well-formed `# vergil-provision:` manifest (line 2), and that the skeleton's Lima
# mode for each include is consistent with the script's declared context
# (root -> system/boot, user -> user). HOST-side; check-* prefix keeps it out of the
# run-tests.sh in-guest test_*.sh glob. Runs in CI and locally.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
fail() { echo "FAIL: $1" >&2; exit 1; }

for s in "${ROOT}"/templates/provision/*.sh; do
  base="$(basename "$s")"
  m="$(sed -n '2p' "$s")"
  case "$m" in
    "# vergil-provision: "*) : ;;
    *) fail "${base}: missing or misplaced manifest on line 2 (got: ${m})" ;;
  esac
  echo "$m" | grep -Eq 'context=(root|user)' || fail "${base}: bad/absent context"
  echo "$m" | grep -Eq 'cadence=(once|boot)'  || fail "${base}: bad/absent cadence"
  # A 'once' script must name a guard; a 'boot' script must not.
  if echo "$m" | grep -q 'cadence=once'; then
    echo "$m" | grep -q 'guard=' || fail "${base}: cadence=once requires a guard="
  fi
done

# Consistency: a user-context script must be included under a `- mode: user` entry in
# the skeleton; a root-context script under `- mode: system` or `- mode: boot`.
skel="${ROOT}/templates/agent.yaml.skel"
while IFS= read -r incpath; do
  base="$(basename "$incpath")"
  ctx="$(sed -n '2p' "${ROOT}/${incpath}" | grep -oE 'context=(root|user)' | cut -d= -f2)"
  mode="$(awk -v marker="@@INCLUDE ${incpath}@@" '
    /- mode:/ { m=$0 }
    index($0, marker) { print m; exit }' "$skel" | grep -oE 'mode: (system|user|boot)' | awk '{print $2}')"
  case "$ctx:$mode" in
    root:system|root:boot|user:user) : ;;
    *) fail "${base}: context=${ctx} but skel mode=${mode} (inconsistent)" ;;
  esac
done < <(grep -oE 'templates/provision/[^@ ]+\.sh' "$skel")

# The Lima-only fj (forgejo-cli) install pins a version and verifies a checksum. The
# pin lives once, as FJ_VERSION and FJ_SHA256 in the skeleton's `# vergil-fj-install`
# entry; the install reads them to build the URL and verify the download, and this
# check reads the same two values (trust on first use: upstream publishes no checksum).
fj_entry="$(awk '
  /^[[:space:]]*# vergil-fj-install$/ { on=1 }
  on && (/^- mode:/ || /^probes:/) { exit }
  on { print }
  ' "$skel")"
[ -n "$fj_entry" ] || fail "skeleton has no '# vergil-fj-install' entry"
fj_version="$(printf '%s\n' "$fj_entry" | sed -n 's/^[[:space:]]*FJ_VERSION="\([0-9][0-9.]*\)"$/\1/p')"
fj_sha="$(printf '%s\n' "$fj_entry" | sed -n 's/^[[:space:]]*FJ_SHA256="\([0-9a-f]\{64\}\)"$/\1/p')"
[ "$(printf '%s\n' "$fj_version" | grep -c .)" = 1 ] || fail "fj install must set FJ_VERSION once to a plain version"
[ "$(printf '%s\n' "$fj_sha" | grep -c .)" = 1 ]     || fail "fj install must set FJ_SHA256 once to a 64-hex SHA-256"
[ "$fj_version" = "0.7.0" ] || fail "fj install pins ${fj_version}, expected the decision record's 0.7.0"
[ "$fj_sha" = "198987908e194704b4a350119596547bc95cd9b6518024d6d02c26f061cfce83" ] \
  || fail "fj install pins an unexpected SHA-256 (the decision record's FORGE_CAPABILITIES value starts 198987908e19)"
# shellcheck disable=SC2016  # the ${...} here is literal text searched for in the install
printf '%s\n' "$fj_entry" | grep -q 'v${FJ_VERSION}/' || fail "fj install URL must be built from FJ_VERSION"
# shellcheck disable=SC2016
printf '%s\n' "$fj_entry" | grep -q '${FJ_SHA256}' || fail "fj install must verify the download against FJ_SHA256"
printf '%s\n' "$fj_entry" | grep -q 'sha256sum -c' || fail "fj install must verify the checksum with sha256sum -c"
[ "$(printf '%s\n' "$fj_entry" | grep -c '0\.7\.0')" = 1 ] || fail "the fj version must appear once in the install: keep it in one place"
[ "$(printf '%s\n' "$fj_entry" | grep -c '198987908e19')" = 1 ] || fail "the fj checksum must appear once in the install: keep it in one place"

echo "PASS: all provision manifests valid and consistent with skeleton modes"

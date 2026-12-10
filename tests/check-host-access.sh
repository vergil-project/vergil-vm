#!/usr/bin/env bash
# tests/check-host-access.sh — Assert the Lima agent template limits what the VM can
# open on the host's gateway address, and that the limit is applied the way the template
# installs system config: written at provisioning, loaded by a unit at every boot, and
# a failure to load it fails provisioning.
#
# Hermetic: templates/lima/host-access.sh runs against a scratch tree
# (VERGIL_HOST_ACCESS_ROOT), with `ip`, `nft` and `systemctl` stubbed on PATH.
# HOST-side. check-* prefix keeps it out of the run-tests.sh in-guest glob.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
SCRIPT="${ROOT}/templates/lima/host-access.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }

# 1) The script is part of the Lima template, after the port-forward step and not in
#    the shared provision scripts (the cloud backends embed those).
[ -f "$SCRIPT" ] || fail "templates/lima/host-access.sh is missing"
grep -q '@@INCLUDE templates/lima/host-access.sh@@' "${ROOT}/templates/agent.yaml.skel" \
  || fail "the skeleton does not include templates/lima/host-access.sh"
grep -q 'vergil_host_access' "${ROOT}/templates/agent.yaml" \
  || fail "templates/agent.yaml does not carry the host-access step"
if grep -rq 'vergil_host_access' "${ROOT}/templates/provision"; then
  fail "the host-access rules are in templates/provision/, which the cloud backends embed"
fi
fwd_line="$(grep -n 'templates/provision/80-port-forwards.sh@@' "${ROOT}/templates/agent.yaml.skel" | cut -d: -f1)"
acc_line="$(grep -n 'templates/lima/host-access.sh@@' "${ROOT}/templates/agent.yaml.skel" | cut -d: -f1)"
[ "$acc_line" -gt "$fwd_line" ] || fail "the host-access step must follow the port-forward step"

# 2) Run it against a scratch tree.
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
# shellcheck disable=SC2016  # literal stub-script text; expands when the stub runs
printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "${STUB_IP_JSON}"' > "$tmp/bin/ip"
# shellcheck disable=SC2016
printf '%s\n' '#!/usr/bin/env bash' \
  'printf "%s\n" "$*" >> "${STUB_LOG}"' \
  'case "$1" in' \
  '  -f) [ -z "${STUB_NFT_LOAD_FAIL:-}" ] ;;' \
  '  list) cat "${STUB_NFT_LIST}" ;;' \
  'esac' > "$tmp/bin/nft"
# shellcheck disable=SC2016
printf '%s\n' '#!/usr/bin/env bash' \
  'printf "systemctl %s\n" "$*" >> "${STUB_LOG}"' \
  '[ "$1 $2" != "${STUB_SYSTEMCTL_FAIL:-}" ]' > "$tmp/bin/systemctl"
chmod +x "$tmp/bin/ip" "$tmp/bin/nft" "$tmp/bin/systemctl"

GATEWAY=192.168.104.2
# run_case <name> <ip json> <port forwards> — runs the script in a fresh tree; sets $tree, $rc.
run_case() {
  tree="$tmp/$1"
  mkdir -p "$tree/etc/vergil"
  printf 'export PORT_FORWARDS="%s"\n' "$3" > "$tree/etc/vergil/provision.env"
  : > "$tree/log"
  printf 'chain output {\n  ip daddr { %s } meta l4proto { tcp, udp } drop\n}\n' "$GATEWAY" > "$tree/nft-list"
  [ -z "${LIST_OVERRIDE:-}" ] || printf '%s\n' "$LIST_OVERRIDE" > "$tree/nft-list"
  rc=0
  PATH="$tmp/bin:$PATH" VERGIL_HOST_ACCESS_ROOT="$tree" STUB_IP_JSON="$2" STUB_LOG="$tree/log" \
    STUB_NFT_LIST="$tree/nft-list" bash "$SCRIPT" >"$tree/out" 2>&1 || rc=$?
}

DEFAULT_ROUTE='[{"dst":"default","gateway":"192.168.104.2","dev":"eth0"}]'

run_case ok "$DEFAULT_ROUTE" "8080|host.lima.internal:9000"
[ "$rc" = 0 ] || { cat "$tree/out" >&2; fail "the script failed on a good input (exit ${rc})"; }
rules="$tree/etc/vergil/host-access.nft"
unit="$tree/etc/systemd/system/vergil-host-access.service"
[ -f "$rules" ] || fail "no ruleset was written"
[ -f "$unit" ] || fail "no boot unit was written"
# The drop covers new TCP and UDP to the gateway, in both the output and forward chains.
[ "$(grep -c "ip daddr { ${GATEWAY} } meta l4proto { tcp, udp } drop" "$rules")" = 2 ] \
  || fail "the ruleset does not drop TCP and UDP to ${GATEWAY} in both chains"
# Everything it allows, and nothing else, ahead of the drop.
[ "$(grep -c "ip daddr { ${GATEWAY} } udp dport { 53, 67 } accept" "$rules")" = 2 ] \
  || fail "DNS and DHCP over UDP are not allowed"
[ "$(grep -c "ip daddr { ${GATEWAY} } tcp dport { 53, 9000 } accept" "$rules")" = 2 ] \
  || fail "the TCP allow list is not DNS and the declared forward target"
# The VM reaches the forge at its services-hosts address, not through the gateway, so no
# rule may name the forge's port on the gateway.
if grep -q '3300' "$rules"; then fail "the ruleset names port 3300 (the forge's port on the gateway)"; fi
if grep -q 'FORGE_PORT' "$SCRIPT"; then fail "templates/lima/host-access.sh still sets FORGE_PORT"; fi
[ "$(grep -c 'ct state established,related accept' "$rules")" = 2 ] \
  || fail "replies on established connections are not allowed"
if grep -Eq 'dport \{[^}]*\b22\b' "$rules"; then fail "port 22 is allowed"; fi
# The guest's SSH replies to the gateway pass by port, whatever their tracking state. The
# rule is non-SYN and source-port 22 only, in the output chain only, once, ahead of the drop.
ssh_rule="ip daddr { ${GATEWAY} } tcp sport 22 tcp flags & syn == 0 accept"
chain_of() {  # chain_of <name> -> that chain's block of the ruleset
  awk -v name="$1" '$0 == "  chain " name " {" {f=1} f {print} f && $0 == "  }" {exit}' "$rules"
}
out_chain="$(chain_of output)"
fwd_chain="$(chain_of forward)"
[ -n "$out_chain" ] || fail "the output chain is missing from the ruleset"
[ -n "$fwd_chain" ] || fail "the forward chain is missing from the ruleset"
[ "$(grep -cF "$ssh_rule" "$rules")" = 1 ] || fail "the SSH reply rule is not in the ruleset exactly once"
grep -qF "$ssh_rule" <<<"$out_chain" || fail "the SSH reply rule is not in the output chain"
if grep -qF "$ssh_rule" <<<"$fwd_chain"; then fail "the SSH reply rule is in the forward chain"; fi
ssh_line="$(grep -nF "$ssh_rule" <<<"$out_chain" | cut -d: -f1)"
drop_line="$(grep -nF 'meta l4proto { tcp, udp } drop' <<<"$out_chain" | cut -d: -f1)"
[ "$ssh_line" -lt "$drop_line" ] || fail "the SSH reply rule does not sit ahead of the drop"
# Only its own table is touched, and the rules never flush the ruleset.
if grep -q 'flush' "$rules"; then fail "the ruleset flushes"; fi
grep -q '^delete table inet vergil_host_access$' "$rules" || fail "the table is not replaced as a whole"
# Persistent: a unit enabled for boot, started before the network, and restarted now.
grep -q '^Before=network-pre.target$' "$unit" || fail "the unit does not load before the network"
grep -q '^WantedBy=sysinit.target$' "$unit" || fail "the unit is not wanted at boot"
grep -q 'ExecStart=.*nft -f /etc/vergil/host-access.nft$' "$unit" || fail "the unit does not load the ruleset"
grep -q '^systemctl enable vergil-host-access.service$' "$tree/log" || fail "the unit is not enabled"
grep -q '^systemctl restart vergil-host-access.service$' "$tree/log" || fail "the unit is not started"
grep -q '^list chain inet vergil_host_access output$' "$tree/log" || fail "the loaded rule is not checked"

# 3) It fails loudly, with a named error, and never carries on.
expect_failure() {  # expect_failure <case name> <message fragment>
  [ "$rc" != 0 ] || fail "$1: the script succeeded"
  grep -q "$2" "$tree/etc/vergil/provision-error" || fail "$1: provision-error does not say '$2'"
}
run_case no-route '[]' ""
expect_failure "no default route" "no IPv4 default route"
run_case bad-gateway '[{"dst":"default","gateway":"x;y"}]' ""
expect_failure "malformed gateway" "unexpected gateway"
run_case bad-forward "$DEFAULT_ROUTE" "8080|host.lima.internal:abc"
expect_failure "malformed forward" "no numeric target port"
STUB_SYSTEMCTL_FAIL="restart vergil-host-access.service" run_case no-load "$DEFAULT_ROUTE" ""
expect_failure "unit fails to load" "failed to load the rules"
LIST_OVERRIDE='chain output { }' run_case no-drop "$DEFAULT_ROUTE" ""
expect_failure "drop rule absent" "drop rule is not loaded"

echo "PASS: the Lima template limits the VM's access to the host gateway and fails loudly when it cannot"

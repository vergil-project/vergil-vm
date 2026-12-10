#!/bin/bash
# vergil-host-access: Lima-only; limits what the VM can open on the host's gateway address.
set -eux -o pipefail
# VERGIL_HOST_ACCESS_ROOT prefixes every path, so tests/check-host-access.sh can run this
# script against a scratch tree. It is empty in the VM.
ROOT="${VERGIL_HOST_ACCESS_ROOT:-}"
CONF_DIR="${ROOT}/etc/vergil"
RULES="${CONF_DIR}/host-access.nft"
UNIT_NAME=vergil-host-access.service
UNIT="${ROOT}/etc/systemd/system/${UNIT_NAME}"
TABLE=vergil_host_access

# What the VM may open on the gateway (TCP unless noted):
#   53 (UDP and TCP)  DNS: the resolver forwards to the gateway
#   67 (UDP)          DHCP: lease renewal goes to the gateway
#   FORGE_PORT        the forge's port on the gateway
#   each declared port-forward target port (80-port-forwards.sh relays to it)
# Lima's SSH connection is opened by the host before connection tracking is on, on
# first boot, so it is untracked: the guest's replies on it show as new packets and
# would hit the drop. The output chain therefore also accepts the guest's non-SYN
# packets from port 22 to the gateway, whatever their tracking state. The forward
# chain does not get this rule, since containers own their network namespaces. A
# connection the guest opens to the gateway starts with a SYN, which this rule does
# not match. Every other new TCP or UDP connection to the gateway is dropped.
FORGE_PORT=3300

fail() {
  printf 'ERROR: host access: %s\n' "$1" | tee "${CONF_DIR}/provision-error" >&2
  exit 1
}

mkdir -p "$CONF_DIR" "${ROOT}/etc/systemd/system"
# shellcheck disable=SC1091  # guest-only file, written at boot by the backend; not in the repo
. "${CONF_DIR}/provision.env"

command -v nft >/dev/null 2>&1 || fail "nft is not installed"
nft_bin="$(command -v nft)"

# The gateway is the default route's next hop: Lima's host.lima.internal, on the
# default network and on user-v2 alike.
gateways="$(ip -j -4 route show default | jq -r '.[].gateway // empty' | sort -u | paste -sd, -)"
[ -n "$gateways" ] || fail "the VM has no IPv4 default route, so there is no gateway to limit"
case "$gateways" in
  *[!0-9.,]*) fail "unexpected gateway address list: ${gateways}" ;;
esac

tcp_ports="53, ${FORGE_PORT}"
if [ -n "${PORT_FORWARDS:-}" ]; then
  IFS=';' read -ra fwds <<< "$PORT_FORWARDS"
  for f in "${fwds[@]}"; do
    to="${f#*|}"
    p="${to##*:}"
    case "$p" in
      '' | *[!0-9]*) fail "port_forwards entry \"${f}\" has no numeric target port" ;;
    esac
    if [ "$p" -lt 1 ] || [ "$p" -gt 65535 ]; then
      fail "port_forwards entry \"${f}\" has a target port outside 1-65535"
    fi
    tcp_ports="${tcp_ports}, ${p}"
  done
fi

rules_chain() {  # rules_chain <name> <hook> <ssh replies: yes|no>
  printf '  chain %s {\n' "$1"
  printf '    type filter hook %s priority 0; policy accept;\n' "$2"
  printf '    ip daddr { %s } ct state established,related accept\n' "$gateways"
  if [ "$3" = yes ]; then
    printf '    ip daddr { %s } tcp sport 22 tcp flags & syn == 0 accept\n' "$gateways"
  fi
  printf '    ip daddr { %s } udp dport { 53, 67 } accept\n' "$gateways"
  printf '    ip daddr { %s } tcp dport { %s } accept\n' "$gateways" "$tcp_ports"
  printf '    ip daddr { %s } meta l4proto { tcp, udp } drop\n' "$gateways"
  printf '  }\n'
}

# The table is replaced as a whole and nothing else in the ruleset is touched.
want="$(
  printf 'table inet %s\ndelete table inet %s\ntable inet %s {\n' "$TABLE" "$TABLE" "$TABLE"
  rules_chain output output yes
  rules_chain forward forward no
  printf '}\n'
)"
printf '%s\n' "$want" > "$RULES"
chmod 0644 "$RULES"

# The unit loads the rules at every boot, before the network comes up, so no
# window opens between boot and provisioning.
cat > "$UNIT" <<UNITFILE
[Unit]
Description=Vergil: limit the VM's access to the host gateway
DefaultDependencies=no
After=local-fs.target
Before=network-pre.target
Wants=network-pre.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=${nft_bin} -f /etc/vergil/host-access.nft

[Install]
WantedBy=sysinit.target
UNITFILE
chmod 0644 "$UNIT"

systemctl daemon-reload
systemctl enable "$UNIT_NAME" || fail "could not enable ${UNIT_NAME}"
systemctl restart "$UNIT_NAME" || fail "${UNIT_NAME} failed to load the rules (see: journalctl -u ${UNIT_NAME})"

# Check what the kernel holds, not what was written.
loaded="$("$nft_bin" list chain inet "$TABLE" output)" || fail "the ${TABLE} table is not loaded"
grep -q 'meta l4proto { tcp, udp } drop' <<<"$loaded" || fail "the ${TABLE} drop rule is not loaded"

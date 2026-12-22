#!/usr/bin/env bash
set -euo pipefail

CONFIG="${1:-out/.config}"
if [[ ! -f "$CONFIG" ]]; then
  echo "ERROR: config not found: $CONFIG" >&2
  exit 2
fi

# MUST: wajib untuk milestone Halium (boot container + debug + AppArmor)
must=(
  CONFIG_DEVTMPFS
  CONFIG_VT
  CONFIG_NAMESPACES
  CONFIG_NET_NS
  CONFIG_PID_NS
  CONFIG_IPC_NS
  CONFIG_UTS_NS
  CONFIG_CGROUPS
  CONFIG_CGROUP_CPUACCT
  CONFIG_CGROUP_DEVICE
  CONFIG_CGROUP_FREEZER
  CONFIG_CGROUP_SCHED
  CONFIG_CPUSETS
  CONFIG_MEMCG
  CONFIG_KEYS
  CONFIG_VETH
  CONFIG_BRIDGE
  CONFIG_BRIDGE_NETFILTER
  CONFIG_IP_NF_FILTER
  CONFIG_IP_NF_TARGET_MASQUERADE
  CONFIG_NETFILTER_XT_MATCH_ADDRTYPE
  CONFIG_NETFILTER_XT_MATCH_CONNTRACK
  CONFIG_NETFILTER_XT_MATCH_IPVS
  CONFIG_NETFILTER_XT_MARK
  CONFIG_NETFILTER_XT_TARGET_CHECKSUM
  CONFIG_IP_NF_NAT
  CONFIG_NF_NAT
  CONFIG_POSIX_MQUEUE
  CONFIG_SYSVIPC
  CONFIG_ANDROID
  CONFIG_ANDROID_BINDER_IPC
  CONFIG_ASHMEM
  CONFIG_SECURITY_APPARMOR
  CONFIG_SECURITY_APPARMOR_BOOTPARAM_VALUE
  CONFIG_PSTORE
  CONFIG_PSTORE_CONSOLE
  CONFIG_PSTORE_RAM
  CONFIG_PSTORE_PMSG
  CONFIG_USB_CONFIGFS
  CONFIG_USB_CONFIGFS_RNDIS
  CONFIG_USB_CONFIGFS_MASS_STORAGE
  CONFIG_USB_CONFIGFS_F_FS
  CONFIG_USB_CONFIGFS_ACM
  CONFIG_USB_CONFIGFS_NCM
  CONFIG_TMPFS_XATTR
  CONFIG_TMPFS_POSIX_ACL
  CONFIG_TUN
  CONFIG_FANOTIFY
  CONFIG_INOTIFY_USER
)

# SHOULD: sangat diinginkan, tapi bisa tidak ada di tree 4.14 tertentu
should=(
  CONFIG_ANDROID_BINDERFS
  CONFIG_DEFAULT_SECURITY_APPARMOR
  CONFIG_SECURITY_SELINUX_BOOTPARAM
  CONFIG_NETFILTER_XT_MATCH_COMMENT
  CONFIG_IP6_NF_TARGET_MASQUERADE
  CONFIG_BRIDGE_VLAN_FILTERING
  CONFIG_CGROUP_BPF
  CONFIG_BPF_SYSCALL
  CONFIG_OVERLAY_FS
)

echo "== Halium mandatory config check =="
echo "config: $CONFIG"
echo

fail=0
ok=0
missing=0
warn=0

check_sym() {
  local sym="$1" level="$2"
  local line
  line=$(grep -nE "^${sym}=|^# ${sym} is not set" "$CONFIG" | head -n1 || true)
  if [[ -z "$line" ]]; then
    printf '%-8s %s (not present in .config)\n' "MISSING" "$sym"
    if [[ "$level" == "MUST" ]]; then missing=$((missing+1)); fail=$((fail+1)); else warn=$((warn+1)); fi
    return
  fi
  if echo "$line" | grep -qE "^#"; then
    printf '%-8s %s (%s)\n' "OFF" "$sym" "$(echo "$line" | sed 's/^[0-9]*://')"
    if [[ "$level" == "MUST" ]]; then fail=$((fail+1)); else warn=$((warn+1)); fi
  else
    printf '%-8s %s (%s)\n' "OK" "$sym" "$(echo "$line" | sed 's/^[0-9]*://')"
    ok=$((ok+1))
  fi
}

echo "-- MUST --"
for s in "${must[@]}"; do
  check_sym "$s" MUST
done

echo
echo "-- SHOULD --"
for s in "${should[@]}"; do
  check_sym "$s" SHOULD
done

# Special checks
echo
echo "== Special checks =="
binder=$(grep -E '^CONFIG_ANDROID_BINDER_DEVICES=' "$CONFIG" | head -n1 || true)
if [[ -n "$binder" ]]; then
  echo "OK       CONFIG_ANDROID_BINDER_DEVICES  ($binder)"
else
  echo "MISSING  CONFIG_ANDROID_BINDER_DEVICES"
  fail=$((fail+1))
fi

apparmor_boot=$(grep -E '^CONFIG_SECURITY_APPARMOR_BOOTPARAM_VALUE=' "$CONFIG" | head -n1 || true)
if [[ "$apparmor_boot" == "CONFIG_SECURITY_APPARMOR_BOOTPARAM_VALUE=1" ]]; then
  echo "OK       APPARMOR_BOOTPARAM_VALUE=1"
else
  echo "BAD      ${apparmor_boot:-CONFIG_SECURITY_APPARMOR_BOOTPARAM_VALUE missing}"
  fail=$((fail+1))
fi

echo
printf 'Summary: OK=%d MUST_FAIL=%d SHOULD_WARN=%d\n' "$ok" "$fail" "$warn"
if [[ $fail -gt 0 ]]; then
  echo "RESULT: FAIL (mandatory missing/off)"
  exit 1
fi
echo "RESULT: PASS (mandatory all active)"

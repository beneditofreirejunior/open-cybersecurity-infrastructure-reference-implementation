#!/bin/bash
# Server hardening profile for Amazon Linux 2023, applied once at boot in the
# adoption stage. It sets the operating system rules selected in
# modules/network-segmentation/hardening/server-profile-amazon-linux-2023.md.
# Rule V-273994 (volume encryption) is set by the instance resource, and rule
# V-273999 (supported release) by the image that the deployment resolves.
#
# Each step is logged in /var/log/ocir-hardening.log. A failed step does not
# stop the others, and test T7 reports the result of every rule.
set -uo pipefail

log=/var/log/ocir-hardening.log
failures=0

step() {
  local id="$1"
  shift
  if "$@" >>"$log" 2>&1; then
    echo "$(date -u +%FT%TZ) OK   $id" >>"$log"
  else
    echo "$(date -u +%FT%TZ) FAIL $id" >>"$log"
    failures=$((failures + 1))
  fi
}

set_dnf_main() {
  local key="$1" value="$2" file=/etc/dnf/dnf.conf
  if grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "$file"; then
    sed -Ei "s/^[[:space:]]*${key}[[:space:]]*=.*/${key}=${value}/" "$file"
  else
    sed -i "/^\[main\]/a ${key}=${value}" "$file"
  fi
}

repos_gpgcheck() {
  sed -Ei 's/^[[:space:]]*gpgcheck[[:space:]]*=.*/gpgcheck=1/' /etc/yum.repos.d/*.repo
}

import_vendor_key() {
  rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-amazon-linux-2023
}

remove_packages() {
  local p
  for p in "$@"; do
    if rpm -q "$p" >/dev/null 2>&1; then
      dnf -y --disablerepo='*' remove "$p" || return 1
    fi
  done
}

install_packages() {
  local p missing=()
  for p in "$@"; do
    rpm -q "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  [ "${#missing[@]}" -eq 0 ] || dnf -y install "${missing[@]}"
}

mask_autofs() {
  systemctl disable --now autofs.service 2>/dev/null
  systemctl mask autofs.service
}

kernel_parameters() {
  cat >/etc/sysctl.d/99-ocir-hardening.conf <<'EOF'
kernel.dmesg_restrict = 1
kernel.perf_event_paranoid = 2
kernel.kptr_restrict = 1
kernel.unprivileged_bpf_disabled = 1
kernel.yama.ptrace_scope = 1
kernel.randomize_va_space = 2
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
kernel.kexec_load_disabled = 1
EOF
  sysctl -p /etc/sysctl.d/99-ocir-hardening.conf
}

selinux_enforcing() {
  sed -Ei 's/^SELINUX=.*/SELINUX=enforcing/; s/^SELINUXTYPE=.*/SELINUXTYPE=targeted/' /etc/selinux/config
  setenforce 1
}

ssh_settings() {
  cat >/etc/ssh/sshd_config.d/00-ocir-hardening.conf <<'EOF'
GSSAPIAuthentication no
KerberosAuthentication no
RekeyLimit 1G 1h
PermitEmptyPasswords no
PermitRootLogin no
ClientAliveInterval 600
ClientAliveCountMax 1
UsePAM yes
EOF
  chmod 0600 /etc/ssh/sshd_config.d/00-ocir-hardening.conf
  sshd -t && systemctl enable sshd && systemctl restart sshd
}

shell_timeout() {
  echo 'declare -xr TMOUT=600' >/etc/profile.d/tmout.sh
}

default_umask() {
  if grep -Eq '^[[:space:]]*UMASK[[:space:]]' /etc/login.defs; then
    sed -Ei 's/^[[:space:]]*UMASK[[:space:]].*/UMASK 077/' /etc/login.defs
  else
    echo 'UMASK 077' >>/etc/login.defs
  fi
}

unique_uids() {
  [ -z "$(cut -d: -f3 /etc/passwd | sort | uniq -d)" ]
}

sticky_bit() {
  find / -xdev -type d -perm -0002 ! -perm -1000 -exec chmod +t {} +
}

# The STIG audit rules are written for x86_64. On ARM (aarch64), some of the
# listed system calls do not exist, so each list keeps only the calls that
# the running architecture provides.
syscalls() {
  local arch name calls out=()
  arch="$(uname -m)"
  IFS=, read -ra calls <<<"$1"
  for name in "${calls[@]}"; do
    ausyscall "$arch" "$name" --exact >/dev/null 2>&1 && out+=("$name")
  done
  local IFS=,
  echo "${out[*]}"
}

audit_rules() {
  local auid='-F auid>=1000 -F auid!=unset'
  sed -i '/^-a task,never/d' /etc/audit/rules.d/*.rules
  cat >/etc/audit/rules.d/50-ocir-stig.rules <<EOF
-a always,exit -F arch=b64 -S execve -C uid!=euid -F euid=0 -k execpriv
-a always,exit -F arch=b64 -S execve -C gid!=egid -F egid=0 -k execpriv
-a always,exit -F arch=b64 -S $(syscalls chmod,fchmod,fchmodat) $auid -k perm_mod
-a always,exit -F arch=b64 -S $(syscalls chown,fchown,fchownat,lchown) $auid -k perm_mod
-a always,exit -F arch=b64 -S $(syscalls init_module,finit_module) $auid -k module_chng
-a always,exit -F arch=b64 -S $(syscalls rename,unlink,rmdir,renameat,unlinkat) $auid -k delete
-a always,exit -F path=/usr/bin/sudo -F perm=x $auid -k priv_cmd
EOF
  augenrules --load
}

audit_log_permissions() {
  sed -Ei 's/^[[:space:]]*log_group[[:space:]]*=.*/log_group = root/' /etc/audit/auditd.conf
  chown root /var/log/audit
  chgrp root /var/log/audit/*
  chmod 0600 /var/log/audit/*
}

time_source() {
  local conf=/etc/chrony.conf
  if ! grep -Eq '^[[:space:]]*server[[:space:]]+169\.254\.169\.123([[:space:]]|$)' "$conf"; then
    echo 'server 169.254.169.123 prefer iburst minpoll 4 maxpoll 4' >>"$conf"
  fi
  sed -Ei '/^[[:space:]]*(server|pool)[[:space:]]/{/maxpoll/!s/$/ maxpoll 16/}' "$conf"
  systemctl enable chronyd && systemctl restart chronyd
}

echo "$(date -u +%FT%TZ) start" >>"$log"

# Software integrity
step V-273995 set_dnf_main gpgcheck 1
step V-273996 set_dnf_main localpkg_gpgcheck 1
step V-273998 repos_gpgcheck
step vendor-key import_vendor_key

# Services and packages
step V-274007..V-274011 remove_packages vsftpd sendmail telnet-server nfs-utils gssproxy
step packages install_packages crypto-policies openssh-server audit rsyslog chrony
step V-274000 systemctl is-active --quiet systemd-journald
step V-274173 systemctl mask debug-shell.service
step V-274182 mask_autofs

# Kernel and mandatory access control
step kernel kernel_parameters
step V-274152..V-274153 selinux_enforcing

# SSH, sessions and accounts
step ssh ssh_settings
step V-274142 shell_timeout
step V-274145 default_umask
step V-274160 unique_uids
step V-274164 sticky_bit

# Audit and logging
step V-274018 systemctl enable --now auditd
step audit-rules audit_rules
step audit-logs audit_log_permissions
step V-284944 systemctl enable --now rsyslog
step V-274125 chmod go-w /var/log

# Time synchronization
step time time_source

echo "$(date -u +%FT%TZ) end, failed steps: $failures" >>"$log"
[ "$failures" -eq 0 ]

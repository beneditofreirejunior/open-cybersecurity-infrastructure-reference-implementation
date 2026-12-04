#!/bin/bash
# Test T7: checks the rules of the server hardening profile for Amazon Linux
# 2023 on the local instance. The check is read-only and must run as root.
#
# Output: one CSV line per rule (group_id,stig_id,result,observed), where
# result is PASS, FAIL, or NA (not applicable, as the STIG defines it).
# Rule V-273994 (volume encryption) is checked through the EC2 API by
# run-t7.sh, so it is not listed here.
set -uo pipefail
export LC_ALL=C

echo "group_id,stig_id,result,observed"

# emit <group id> <stig id> <exit status of the test> <observed value>
emit() {
  local result=FAIL observed="${4//\"/\'}"
  [ "$3" -eq 0 ] && result=PASS
  printf '%s,%s,%s,"%s"\n' "$1" "$2" "$result" "$observed"
}

emit_na() {
  printf '%s,%s,NA,"%s"\n' "$1" "$2" "$3"
}

dnf_main() {
  awk -F= -v k="$1" '/^\[/ {s = ($0 == "[main]")} s && $1 ~ "^[ \t]*" k "[ \t]*$" {gsub(/[ \t]/, "", $2); v = $2} END {print v}' /etc/dnf/dnf.conf
}

# dnf accepts 1, True, yes, or on for a boolean option.
is_true() { [[ ${1,,} =~ ^(1|true|yes|on)$ ]]; }

package() {
  local state
  if rpm -q "$1" >/dev/null 2>&1; then state="$(rpm -q "$1")"; else state="$1 not installed"; fi
  echo "$state"
}

pkg_absent() {
  local status=0
  rpm -q "$3" >/dev/null 2>&1 && status=1
  emit "$1" "$2" "$status" "$(package "$3")"
}

pkg_present() {
  rpm -q "$3" >/dev/null 2>&1
  emit "$1" "$2" $? "$(package "$3")"
}

unit_state() {
  echo "enabled=$(systemctl is-enabled "$1" 2>/dev/null) active=$(systemctl is-active "$1" 2>/dev/null)"
}

# The value must be set at runtime and in a file under /etc/sysctl.d or in
# /etc/sysctl.conf.
kernel_parameter() {
  local runtime file status
  runtime="$(sysctl -n "$3" 2>/dev/null)"
  file="$(grep -hsE "^[[:space:]]*${3//./\\.}[[:space:]]*=" /etc/sysctl.conf /etc/sysctl.d/*.conf | tail -n 1 | sed -E 's/.*=[[:space:]]*//')"
  [[ $runtime == "$4" && $file == "$4" ]]; status=$?
  emit "$1" "$2" "$status" "runtime=$runtime file=${file:-none}"
}

ssh_option() {
  local value status
  value="$(sshd -T 2>/dev/null | awk -v k="$3" '$1 == k {$1 = ""; sub(/^ /, ""); print; exit}')"
  [[ $value == "$4" ]]; status=$?
  emit "$1" "$2" "$status" "$3 ${value:-not set}"
}

loaded_audit_rules="$(auditctl -l 2>/dev/null)"

# Every system call of the list that the architecture provides must appear in
# a loaded rule with the given key.
audit_syscalls() {
  local loaded name arch calls status missing=()
  arch="$(uname -m)"
  loaded=" $(grep -- "key=$3" <<<"$loaded_audit_rules" | grep -o -- '-S [^ ]*' | sed 's/-S //' | tr ',\n' '  ') "
  IFS=, read -ra calls <<<"$4"
  for name in "${calls[@]}"; do
    ausyscall "$arch" "$name" --exact >/dev/null 2>&1 || continue
    [[ $loaded == *" $name "* ]] || missing+=("$name")
  done
  [ "${#missing[@]}" -eq 0 ]; status=$?
  emit "$1" "$2" "$status" "key=$3 missing=${missing[*]:-none}"
}

# Software integrity and support
gpgcheck="$(dnf_main gpgcheck)"
key_print="$(gpg --show-keys --with-colons /etc/pki/rpm-gpg/RPM-GPG-KEY-amazon-linux-2023 2>/dev/null | awk -F: '/^fpr/ {print $10; exit}')"
imported="$(rpm -q gpg-pubkey 2>/dev/null | grep -v 'not installed' | tr '\n' ' ')"
is_true "$gpgcheck" && [[ -n $key_print && -n $imported ]]; status=$?
emit V-273995 AZLX-23-000110 "$status" "gpgcheck=${gpgcheck:-unset} key=${key_print:-missing} imported=${imported:-none}"
localpkg="$(dnf_main localpkg_gpgcheck)"
is_true "$localpkg"; status=$?
emit V-273996 AZLX-23-000115 "$status" "localpkg_gpgcheck=${localpkg:-unset}"
is_true "$gpgcheck"; status=$?
emit V-273997 AZLX-23-000120 "$status" "gpgcheck=${gpgcheck:-unset}"
repos_without="$(grep -LE '^[[:space:]]*gpgcheck[[:space:]]*=[[:space:]]*1' /etc/yum.repos.d/*.repo 2>/dev/null | tr '\n' ' ')"
repos_off="$(grep -lE '^[[:space:]]*gpgcheck[[:space:]]*=[[:space:]]*(0|[Ff]alse)' /etc/yum.repos.d/*.repo 2>/dev/null | tr '\n' ' ')"
[[ -z $repos_without && -z $repos_off ]]; status=$?
emit V-273998 AZLX-23-000125 "$status" "without gpgcheck=1: ${repos_without:-none} disabled: ${repos_off:-none}"
release="$(awk -F= '$1 == "ID" || $1 == "VERSION_ID" {gsub(/"/, "", $2); printf "%s ", $2}' /etc/os-release)"
[[ $release == "amzn 2023 " ]]; status=$?
emit V-273999 AZLX-23-000130 "$status" "$(cat /etc/system-release 2>/dev/null)"

# Services and packages
systemctl is-active --quiet systemd-journald
emit V-274000 AZLX-23-000135 $? "$(unit_state systemd-journald)"
pkg_absent V-274007 AZLX-23-000300 vsftpd
pkg_absent V-274008 AZLX-23-000305 sendmail
pkg_absent V-274009 AZLX-23-000310 nfs-utils
pkg_absent V-274010 AZLX-23-000315 telnet-server
pkg_absent V-274011 AZLX-23-000320 gssproxy
pkg_present V-274040 AZLX-23-001195 crypto-policies
debug_shell="$(systemctl is-enabled debug-shell.service 2>/dev/null)"
[[ $debug_shell == masked ]]; status=$?
emit V-274173 AZLX-23-002555 "$status" "debug-shell ${debug_shell:-unknown}"
autofs="$(systemctl is-enabled autofs.service 2>/dev/null)"
if ! rpm -q autofs >/dev/null 2>&1 && [[ $autofs != masked ]]; then
  emit_na V-274182 AZLX-23-002600 "autofs not installed"
else
  [[ $autofs == masked ]]; status=$?
  emit V-274182 AZLX-23-002600 "$status" "autofs ${autofs:-unknown}"
fi

# Kernel
kernel_parameter V-274001 AZLX-23-000200 kernel.dmesg_restrict 1
kernel_parameter V-274002 AZLX-23-000205 kernel.perf_event_paranoid 2
kernel_parameter V-274003 AZLX-23-000210 kernel.kptr_restrict 1
kernel_parameter V-274004 AZLX-23-000215 kernel.unprivileged_bpf_disabled 1
kernel_parameter V-274005 AZLX-23-000220 kernel.yama.ptrace_scope 1
kernel_parameter V-274006 AZLX-23-000225 kernel.randomize_va_space 2
kernel_parameter V-274169 AZLX-23-002535 fs.protected_hardlinks 1
kernel_parameter V-274170 AZLX-23-002540 fs.protected_symlinks 1
kernel_parameter V-274177 AZLX-23-002575 kernel.kexec_load_disabled 1

# Mandatory access control
selinux_type="$(sed -n 's/^SELINUXTYPE=//p' /etc/selinux/config 2>/dev/null)"
[[ $selinux_type == targeted ]]; status=$?
emit V-274152 AZLX-23-002445 "$status" "SELINUXTYPE=${selinux_type:-unset}"
selinux_mode="$(sed -n 's/^SELINUX=//p' /etc/selinux/config 2>/dev/null)"
selinux_now="$(getenforce 2>/dev/null)"
[[ $selinux_mode == enforcing && $selinux_now == Enforcing ]]; status=$?
emit V-274153 AZLX-23-002450 "$status" "SELINUX=${selinux_mode:-unset} running=${selinux_now:-unknown}"

# SSH
pkg_present V-274038 AZLX-23-001180 openssh-server
systemctl is-active --quiet sshd
emit V-274039 AZLX-23-001185 $? "$(unit_state sshd)"
ssh_option V-274044 AZLX-23-001215 gssapiauthentication no
ssh_option V-274045 AZLX-23-001220 kerberosauthentication no
ssh_option V-274046 AZLX-23-001225 rekeylimit "1073741824 3600"
ssh_option V-274048 AZLX-23-001235 permitemptypasswords no
ssh_option V-274049 AZLX-23-001240 permitrootlogin no
ssh_option V-274050 AZLX-23-001245 clientaliveinterval 600
ssh_option V-274051 AZLX-23-001250 clientalivecountmax 1
ssh_option V-274052 AZLX-23-001255 usepam yes

# Sessions and accounts
tmout="$(grep -hsoE '^[^#]*TMOUT=[0-9]+' /etc/profile.d/*.sh | grep -oE '[0-9]+$' | sort -n | head -n 1)"
[[ -n $tmout ]] && ((tmout > 0 && tmout <= 600)); status=$?
emit V-274142 AZLX-23-002396 "$status" "TMOUT=${tmout:-unset}"
umask_value="$(awk '/^[[:space:]]*UMASK[[:space:]]/ {v = $2} END {print v}' /etc/login.defs)"
[[ $umask_value == 077 ]]; status=$?
emit V-274145 AZLX-23-002410 "$status" "UMASK ${umask_value:-unset}"
duplicate_uids="$(cut -d: -f3 /etc/passwd | sort | uniq -d | tr '\n' ' ')"
[[ -z $duplicate_uids ]]; status=$?
emit V-274160 AZLX-23-002485 "$status" "duplicate UIDs: ${duplicate_uids:-none}"
no_sticky="$(find / -xdev -type d -perm -0002 ! -perm -1000 2>/dev/null | tr '\n' ' ')"
[[ -z $no_sticky ]]; status=$?
emit V-274164 AZLX-23-002500 "$status" "without sticky bit: ${no_sticky:-none}"

# Audit
pkg_present V-274017 AZLX-23-001025 audit
systemctl is-active --quiet auditd
emit V-274018 AZLX-23-001030 $? "$(unit_state auditd)"
execve_uid="$(grep -c -- '-S execve -C uid!=euid -F euid=0 .*key=execpriv' <<<"$loaded_audit_rules")"
execve_gid="$(grep -c -- '-S execve -C gid!=egid -F egid=0 .*key=execpriv' <<<"$loaded_audit_rules")"
((execve_uid >= 1 && execve_gid >= 1)); status=$?
emit V-274086 AZLX-23-002110 "$status" "uid rule=$execve_uid gid rule=$execve_gid"
audit_syscalls V-274087 AZLX-23-002115 perm_mod chmod,fchmod,fchmodat
audit_syscalls V-274088 AZLX-23-002120 perm_mod chown,fchown,fchownat,lchown
audit_syscalls V-274091 AZLX-23-002135 module_chng init_module,finit_module
audit_syscalls V-274094 AZLX-23-002150 delete rename,unlink,rmdir,renameat,unlinkat
sudo_rule="$(grep -c -- '-F path=/usr/bin/sudo -F perm=x .*key=priv_cmd' <<<"$loaded_audit_rules")"
((sudo_rule >= 1)); status=$?
emit V-274112 AZLX-23-002245 "$status" "sudo rule=$sudo_rule"
log_group="$(awk -F= '/^[[:space:]]*log_group/ {gsub(/[ \t]/, "", $2); print $2}' /etc/audit/auditd.conf)"
other_groups="$(find /var/log/audit -maxdepth 1 -type f ! -group root 2>/dev/null | tr '\n' ' ')"
[[ ${log_group:-root} == root && -z $other_groups ]]; status=$?
emit V-274108 AZLX-23-002225 "$status" "log_group=${log_group:-unset} files not group-owned by root: ${other_groups:-none}"
dir_owner="$(stat -c %U /var/log/audit 2>/dev/null)"
[[ $dir_owner == root ]]; status=$?
emit V-274109 AZLX-23-002230 "$status" "directory owner ${dir_owner:-unknown}"
loose_logs="$(find /var/log/audit -maxdepth 1 -type f -perm /0177 2>/dev/null | tr '\n' ' ')"
[[ -z $loose_logs ]]; status=$?
emit V-274110 AZLX-23-002235 "$status" "more permissive than 0600: ${loose_logs:-none}"

# Logging
pkg_present V-274020 AZLX-23-001040 rsyslog
[[ $(systemctl is-enabled rsyslog 2>/dev/null) == enabled && $(systemctl is-active rsyslog 2>/dev/null) == active ]]; status=$?
emit V-284944 AZLX-23-001041 "$status" "$(unit_state rsyslog)"
[[ -z $(find /var/log -maxdepth 0 -perm /0022) ]]; status=$?
emit V-274125 AZLX-23-002315 "$status" "/var/log mode $(stat -c %a /var/log)"

# Time synchronization
pkg_present V-274022 AZLX-23-001050 chrony
systemctl is-active --quiet chronyd
emit V-274023 AZLX-23-001055 $? "$(unit_state chronyd)"
time_lines="$(grep -E '^[[:space:]]*(server|pool)[[:space:]]' /etc/chrony.conf 2>/dev/null)"
amazon_line="$(grep -E '^[[:space:]]*server[[:space:]]+(169\.254\.169\.123|fd00:ec2::123)([[:space:]]|$)' <<<"$time_lines" | head -n 1)"
over_limit="$(awk '{m = ""; for (i = 1; i <= NF; i++) if ($i == "maxpoll") m = $(i + 1); if (m == "" || m + 0 > 16) print $2}' <<<"$time_lines" | tr '\n' ' ')"
[[ -n $amazon_line && -z $over_limit ]]; status=$?
emit V-274175 AZLX-23-002565 "$status" "source: ${amazon_line:-none}. Without maxpoll 16 or lower: ${over_limit:-none}"

exit 0

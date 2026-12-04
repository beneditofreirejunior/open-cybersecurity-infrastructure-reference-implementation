# Server Hardening Profile: Amazon Linux 2023

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0.
  - Based on the DISA Amazon Linux 2023 Security Technical Implementation Guide (STIG), Version 1, Release 5, benchmark date 30 September 2026, and on NIST SP 800-123.

## Objective

This profile defines the hardening applied to Linux servers inside an enclave before they enter production.

It selects 57 of the 187 STIG rules, including 12 of the 21 rules of the highest severity (CAT I). Every rule that is not selected is listed below with the reason, so the scope of the profile is explicit.

In the reference environment, the profile is applied to the payment application and data service instances in the adoption stage. Test T7 checks the selected rules in both stages, so the change between the baseline and the adoption stage is measured.

Rules are identified by their DISA group ID (`V-`) and STIG ID (`AZLX-23-`). The requirement text is shortened from the STIG title. Consult the STIG for the full check and fix procedures. DISA STIGs are works of the U.S. Government and are in the public domain.

## How the profile is applied

- Cloud resources in code apply the storage rule and the instance metadata settings.
- A boot script, [harden-al2023.sh](../../../validation/reference-environment/files/harden-al2023.sh), applies the operating system settings in the adoption stage.
- A check script, [t7-check-hardening.sh](../../../validation/tests/t7-check-hardening.sh), verifies each selected rule for test T7. It runs through AWS Systems Manager in both stages, started by [run-t7.sh](../../../validation/tests/run-t7.sh).
  - The storage rule is checked through the EC2 API.

## Selected rules

### Storage

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-273994 | AZLX-23-000100 | CAT I | Local disk partitions must implement cryptographic mechanisms to prevent unauthorized disclosure or modification of all information that requires at rest protection | Root volume encrypted by the cloud provider (`root_block_device.encrypted = true`) |

### Software integrity and support

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-273995 | AZLX-23-000110 | CAT II | Must ensure cryptographic verification of vendor software packages | `gpgcheck=1` in `/etc/dnf/dnf.conf` |
| V-273996 | AZLX-23-000115 | CAT I | Must check the GPG signature of locally installed software packages before installation | `localpkg_gpgcheck=1` in `/etc/dnf/dnf.conf` |
| V-273997 | AZLX-23-000120 | CAT I | Must check the GPG signature of software packages originating from external software repositories before installation | `gpgcheck=1` in `/etc/dnf/dnf.conf` |
| V-273998 | AZLX-23-000125 | CAT I | Must have GPG signature verification enabled for all software repositories | `gpgcheck=1` in every file under `/etc/yum.repos.d` |
| V-273999 | AZLX-23-000130 | CAT I | Must be a vendor-supported release | Current Amazon Linux 2023 image, resolved from the public AWS parameter at deployment |

### Services and packages

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274000 | AZLX-23-000135 | CAT II | Systemd-journald service must be enabled | `systemd-journald` enabled |
| V-274007 | AZLX-23-000300 | CAT I | Must not have the vsftpd package installed | `vsftpd` not installed |
| V-274008 | AZLX-23-000305 | CAT II | Must not have the sendmail package installed | `sendmail` not installed |
| V-274009 | AZLX-23-000310 | CAT II | Must not have the nfs-utils package installed | `nfs-utils` not installed |
| V-274010 | AZLX-23-000315 | CAT II | Must not have the telnet-server package installed | `telnet-server` not installed |
| V-274011 | AZLX-23-000320 | CAT II | Must not have the gssproxy package installed | `gssproxy` not installed |
| V-274040 | AZLX-23-001195 | CAT I | Must have the crypto-policies package installed | `crypto-policies` installed |
| V-274173 | AZLX-23-002555 | CAT II | Debug-shell systemd service must be disabled | `debug-shell` service disabled and masked |
| V-274182 | AZLX-23-002600 | CAT II | File system automount function must be disabled | `autofs` service masked |

### Kernel

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274001 | AZLX-23-000200 | CAT II | Must restrict access to the kernel message buffer | `kernel.dmesg_restrict = 1` |
| V-274002 | AZLX-23-000205 | CAT II | Must prevent kernel profiling by nonprivileged users | `kernel.perf_event_paranoid = 2` |
| V-274003 | AZLX-23-000210 | CAT II | Must restrict exposed kernel pointer addresses access | `kernel.kptr_restrict = 1` |
| V-274004 | AZLX-23-000215 | CAT II | Must disable access to network bpf system call from nonprivileged processes | `kernel.unprivileged_bpf_disabled = 1` |
| V-274005 | AZLX-23-000220 | CAT II | Must restrict usage of ptrace to descendant processes | `kernel.yama.ptrace_scope = 1` |
| V-274006 | AZLX-23-000225 | CAT II | Must implement address space layout randomization (ASLR) to protect its memory from unauthorized code execution | `kernel.randomize_va_space = 2` |
| V-274169 | AZLX-23-002535 | CAT II | Must enable discretionary access control on hardlinks | `fs.protected_hardlinks = 1` |
| V-274170 | AZLX-23-002540 | CAT II | Must enable kernel parameters to enforce discretionary access control on symlinks | `fs.protected_symlinks = 1` |
| V-274177 | AZLX-23-002575 | CAT II | Must prevent the loading of a new kernel for later execution | `kernel.kexec_load_disabled = 1` |

### Mandatory access control

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274152 | AZLX-23-002445 | CAT II | Must enable the SELinux targeted policy | `SELINUXTYPE=targeted` |
| V-274153 | AZLX-23-002450 | CAT I | Must use a Linux Security Module configured to enforce limits on system services | `SELINUX=enforcing` |

### SSH

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274038 | AZLX-23-001180 | CAT I | Must have SSH installed | `openssh-server` installed |
| V-274039 | AZLX-23-001185 | CAT I | Must implement SSH to protect the confidentiality and integrity of transmitted and received information, as well as information during preparation for transmission | `sshd` service enabled (see Adaptations) |
| V-274044 | AZLX-23-001215 | CAT II | SSH daemon must not allow Generic Security Service Application Program Interface (GSSAPI) authentication | `GSSAPIAuthentication no` |
| V-274045 | AZLX-23-001220 | CAT II | SSH daemon must not allow Kerberos authentication | `KerberosAuthentication no` |
| V-274046 | AZLX-23-001225 | CAT I | Must force a frequent session key renegotiation for SSH connections to the server | `RekeyLimit 1G 1h` |
| V-274048 | AZLX-23-001235 | CAT II | SSHD must not allow blank passwords | `PermitEmptyPasswords no` |
| V-274049 | AZLX-23-001240 | CAT II | Must not permit direct logons to the root account using remote access via SSH | `PermitRootLogin no` |
| V-274050 | AZLX-23-001245 | CAT II | Must be configured so that all network connections associated with SSH traffic are terminated after 10 minutes of becoming unresponsive | `ClientAliveInterval 600` |
| V-274051 | AZLX-23-001250 | CAT II | Must be configured so that all network connections associated with SSH traffic terminate after becoming unresponsive | `ClientAliveCountMax 1` |
| V-274052 | AZLX-23-001255 | CAT I | Must enable the Pluggable Authentication Module (PAM) interface for SSHD | `UsePAM yes` |

### Sessions and accounts

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274142 | AZLX-23-002396 | CAT II | Must automatically exit interactive command shell user sessions after 10 minutes of inactivity | `TMOUT=600` in `/etc/profile.d/tmout.sh` |
| V-274145 | AZLX-23-002410 | CAT II | Must define default permissions for all authenticated users in such a way that the user can only read and modify their own files | `UMASK 077` in `/etc/login.defs` |
| V-274160 | AZLX-23-002485 | CAT II | Must ensure all interactive users have unique User IDs (UIDs) | Unique user IDs (checked) |
| V-274164 | AZLX-23-002500 | CAT II | Must ensure a sticky bit be set on all public directories | Sticky bit on every world-writable directory |

### Audit

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274017 | AZLX-23-001025 | CAT II | Must have the audit package installed | `audit` package installed |
| V-274018 | AZLX-23-001030 | CAT II | Must produce audit records containing information to establish what type of events occurred | `auditd` service enabled and active |
| V-274086 | AZLX-23-002110 | CAT II | Must audit uses of the "execve" system call | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274087 | AZLX-23-002115 | CAT II | Must audit all uses of the chmod, fchmod, and fchmodat system calls | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274088 | AZLX-23-002120 | CAT II | Must audit all uses of the chown, fchown, fchownat, and lchown system calls | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274091 | AZLX-23-002135 | CAT II | Must audit all uses of the init_module and finit_module system calls | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274094 | AZLX-23-002150 | CAT II | Must audit all uses of the rename, unlink, rmdir, renameat, and unlinkat system calls | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274112 | AZLX-23-002245 | CAT II | Must audit all uses of the sudo command | Audit rule from the STIG fix text, in `/etc/audit/rules.d` |
| V-274108 | AZLX-23-002225 | CAT II | Audit logs must be group-owned by root or by a restricted logging group to prevent unauthorized read access | `/var/log/audit` logs group-owned by `root` |
| V-274109 | AZLX-23-002230 | CAT II | Audit log directory must be owned by root to prevent unauthorized read access | `/var/log/audit` owned by `root` |
| V-274110 | AZLX-23-002235 | CAT II | Audit logs file must have mode "0600" or less permissive to prevent unauthorized access to the audit log | Audit log files with mode `0600` |

### Logging

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274020 | AZLX-23-001040 | CAT II | Must have the rsyslog package installed | `rsyslog` installed |
| V-284944 | AZLX-23-001041 | CAT II | Must ensure that the rsyslog service is running and persistent | `rsyslog` service enabled and active |
| V-274125 | AZLX-23-002315 | CAT II | Must ensure the /var/log directory have mode "0755" or less permissive | `/var/log` with mode `0755` |

### Time synchronization

| Group ID | STIG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-274022 | AZLX-23-001050 | CAT II | Must have the chrony package installed | `chrony` installed |
| V-274023 | AZLX-23-001055 | CAT II | Chronyd service must be enabled | `chronyd` service enabled |
| V-274175 | AZLX-23-002565 | CAT II | Must synchronize internal information system clocks to the authoritative time source at least every 24 hours | Amazon Time Sync Service with `maxpoll` 16 or lower (see Adaptations) |

## Adaptations

- V-273994: Disk encryption is provided by the cloud provider for the root volume, instead of encryption inside the operating system.
- V-274038 and V-274039: SSH is installed and running, as the STIG requires.
  - No security group allows port 22. Administrative access uses AWS Systems Manager with IAM authentication.
- V-274175: The authoritative time source is the Amazon Time Sync Service, instead of a U.S. Department of Defense time server.
  - The polling interval stays within the 24 hours that the rule requires.
- V-274087, V-274088, and V-274094: The STIG audit rules list system calls of the x86_64 architecture. The reference instances run on ARM (AArch64), which does not provide `chmod`, `chown`, `lchown`, `rename`, `unlink`, or `rmdir`, only their newer equivalents.
  - The scripts load and check every listed call that the running architecture provides.
- V-274153: SELinux runs in enforcing mode with the targeted policy.
  - The synthetic services of the reference environment run under the default policy. Any effect on them is recorded in the validation notes.

## Rules not selected

| Category | Reason | Group IDs |
|---|---|---|
| FIPS mode and U.S. federal cryptography | These rules require FIPS mode and algorithm lists approved by the U.S. Department of Defense. PCI DSS requires strong cryptography but does not require FIPS-validated modules. Institutions subject to federal requirements should apply them. | V-283441, V-283452, V-274042, V-274043, V-283442, V-283443, V-283440, V-288814, V-274058 |
| U.S. federal notice banner | The required text is the U.S. Department of Defense notice. Institutions display their own legal notice. | V-274065, V-274066 |
| Smart card and PKI logon | Cloud servers in the reference environment have no interactive smart card or PKI logon. | V-274034, V-274036, V-274037, V-274059, V-274060, V-274061, V-274062, V-274063, V-274064, V-274181 |
| Local passwords and account lockout | The reference servers have no local passwords. Administrative access goes through AWS Systems Manager with IAM authentication. Institutions with local interactive accounts should apply these rules. | V-274133, V-274134, V-274135, V-274136, V-274137, V-274138, V-274139, V-274140, V-274143, V-274144, V-274146, V-274147, V-274148, V-274149, V-274150, V-274154, V-274155, V-274156, V-274157, V-274161, V-274162, V-274163, V-274186 |
| Privilege escalation | Systems Manager sessions rely on IAM for access control and on passwordless privilege escalation by design. | V-274012, V-274013, V-274014, V-274015, V-274016, V-274151 |
| Central log forwarding and audit storage actions | These rules depend on a central log server and on storage alerting, which belong to the detection work planned for Phase 2. | V-274019, V-274021, V-274035, V-274067, V-274068, V-274069, V-274070, V-274071, V-274072, V-274073, V-274074, V-274075, V-274076, V-274077, V-274078, V-274079, V-274080, V-274107 |
| File integrity monitoring | Planned with the Continuous Compliance Evidence Framework in Phase 2. | V-274024, V-274025, V-274026 |
| Host firewall and service restrictions | Network filtering is enforced by the enclave security groups and network ACLs, described in the [cloud network controls profile](network-controls-profile-cloud.md). | V-274027, V-274028, V-274030, V-274158, V-274183 |
| Boot parameters and partition layout | These rules change kernel boot parameters or the partition layout and need a reboot or a custom image. Planned for a later version. | V-274167, V-274168, V-274178, V-274179, V-274180, V-274184 |
| Additional audit rules and audit tool protection | Version 1.0 applies a representative audit set. The complete set is planned for a later version. | V-274081, V-274082, V-274083, V-274084, V-274085, V-274089, V-274090, V-274092, V-274093, V-274095, V-274096, V-274097, V-274098, V-274099, V-274100, V-274101, V-274102, V-274103, V-274104, V-274105, V-274111, V-274113, V-274114, V-274115, V-274117, V-274187 |
| System file and directory ownership | The default Amazon Linux 2023 image sets these permissions. Automated checking at scale is planned for a later version. | V-274119, V-274120, V-274121, V-274122, V-274123, V-274124, V-274126, V-274127, V-274128, V-274129, V-274130, V-274131, V-274132, V-274165 |
| Other | Not required by the reference architecture in version 1.0. | V-274031, V-274032, V-274033, V-274047, V-274141, V-274159, V-274166, V-274185 |

## Sources

- Defense Information Systems Agency. *Amazon Linux 2023 Security Technical Implementation Guide*, Version 1, Release 5, 2026.
- National Institute of Standards and Technology. *Guide to General Server Security*, NIST SP 800-123, 2008.

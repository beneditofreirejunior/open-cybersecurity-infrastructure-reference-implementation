# Network Device Hardening Profile: Vendor-Neutral

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0.
  - Based on the DISA Network Device Management Security Requirements Guide (SRG), Version 5, Release 5, dated 1 July 2026.
  - Not validated in the reference environment.

## Objective

This profile defines the hardening of the network devices that institutions place at the edge of an enclave or a vendor connection, such as firewalls, routers, and switches, before they enter production. It is vendor-neutral: each requirement states the setting to reach, not the commands of a specific product.

It selects 29 of the 99 SRG requirements, including 13 of the 17 requirements of the highest severity (CAT I). The selection covers administrative access, authentication, management sessions, logging, time synchronization, SNMP, and configuration and software management. Every requirement that is not selected is listed below with the reason, so the scope of the profile is explicit.

The reference environment runs in the cloud and has no network device of this kind, so this profile is not validated there. In the cloud, the same role is played by the controls of the [cloud network controls profile](network-controls-profile-cloud.md).

Requirements are identified by their DISA group ID (`V-`) and SRG ID (`SRG-APP-`). The requirement text is shortened from the SRG title. Each SRG requirement traces to a NIST SP 800-53 control through a DISA Control Correlation Identifier (CCI). Severity follows the DISA categories, where CAT I is high and CAT II is medium. Consult the SRG for the full check and fix procedures. DISA SRGs are works of the U.S. Government and are in the public domain.

## How to use the profile

- Map each requirement to the DISA STIG of the device, when one exists, or to the vendor hardening guide.
- Record the device commands that meet each requirement in the institution's configuration standard.
- Check the device against the profile before it enters production and after each software update.

## Selected requirements

### Administrative access and authentication

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-202132 | SRG-APP-000516-NDM-000336 | CAT I | Must use at least one authentication server before granting administrative access, and two for boundary devices | Two central authentication servers (TACACS+ or RADIUS) for devices at the edge of an enclave or a vendor connection, and at least one for other devices |
| V-202051 | SRG-APP-000148-NDM-000346 | CAT II | Must have only one local account, used as the account of last resort when the authentication server is unavailable | One local account, used only when no authentication server responds |
| V-202057 | SRG-APP-000164-NDM-000252 | CAT II | Must enforce a minimum 15-character password length | At least 15 characters for the account of last resort |
| V-202019 | SRG-APP-000065-NDM-000214 | CAT II | Must block logon for 15 minutes after three consecutive invalid attempts | Three failed attempts, then a 15-minute block |
| V-264294 | SRG-APP-000820-NDM-000170 | CAT II | Must implement multifactor authentication for privileged access, with one factor provided by a separate device | Multifactor authentication enforced by the authentication server (see Adaptations) |
| V-202017 | SRG-APP-000033-NDM-000212 | CAT I | Must assign appropriate roles or access levels to authenticated users | Roles assigned by the authentication server, with separate read-only and administrator levels at least |
| V-202093 | SRG-APP-000340-NDM-000288 | CAT I | Must prevent non-privileged users from executing privileged functions, including disabling or altering security safeguards | Configuration and security commands available only to the administrator role |
| V-202078 | SRG-APP-000231-NDM-000271 | CAT I | Must allow only authorized administrators to view or change the device configuration and stored files | Configuration and file system access limited to the administrator role |
| V-202064 | SRG-APP-000171-NDM-000258 | CAT I | Must store passwords using an approved salted key derivation function | Local secrets stored with a salted key derivation function, such as PBKDF2 or scrypt |
| V-202065 | SRG-APP-000172-NDM-000259 | CAT I | Must transmit only encrypted representations of passwords | Passwords sent only inside encrypted management sessions and authentication protocols |
| V-202071 | SRG-APP-000178-NDM-000264 | CAT I | Must obscure feedback of authentication information during logon | Passwords not displayed during logon |

### Management protocols and sessions

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-202049 | SRG-APP-000142-NDM-000245 | CAT I | Must prohibit unnecessary or nonsecure functions, ports, protocols, and services | Telnet, HTTP, FTP, TFTP, SNMP versions 1 and 2c, and every unused service disabled |
| V-202018 | SRG-APP-000038-NDM-000213 | CAT II | Must control the flow of management information according to approved policies | Management access accepted only from the institution's management network, through an access list on the management interfaces |
| V-264304 | SRG-APP-000880-NDM-000290 | CAT II | Must separate maintenance sessions from other network sessions by logically separated paths | Dedicated management interface and network, separate from data traffic |
| V-202118 | SRG-APP-000412-NDM-000331 | CAT I | Must protect the confidentiality of remote maintenance sessions with approved cryptography | SSH version 2 and HTTPS with TLS 1.2 or later (see Adaptations) |
| V-202117 | SRG-APP-000411-NDM-000330 | CAT I | Must protect the integrity of nonlocal maintenance and diagnostic communications with a keyed-hash message authentication code (HMAC) | SSH and TLS with SHA-2 message authentication (see Adaptations) |
| V-202074 | SRG-APP-000190-NDM-000267 | CAT I | Must end management sessions at logout or after five minutes of inactivity | Idle timeout of five minutes on console, SSH, and HTTPS sessions |

### Logging

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-202123 | SRG-APP-000503-NDM-000320 | CAT II | Must generate audit records for successful and unsuccessful logon attempts | Logon success and failure logged |
| V-202124 | SRG-APP-000504-NDM-000321 | CAT II | Must generate audit records for privileged activities and other system-level access | Privileged activity logged on the device and in the accounting of the authentication server |
| V-202036 | SRG-APP-000101-NDM-000231 | CAT II | Must record the full text of privileged commands | Command accounting for every configuration command |
| V-213467 | SRG-APP-000516-NDM-000350 | CAT I | Must send log data to at least one central log server, and to two for boundary devices | Two central log servers for devices at the edge of an enclave or a vendor connection, and at least one for other devices |
| V-202102 | SRG-APP-000374-NDM-000299 | CAT II | Must record time stamps that can be mapped to Coordinated Universal Time (UTC) | Time stamps in UTC, or with the UTC offset |

### Time synchronization

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-264307 | SRG-APP-000920-NDM-000320 | CAT II | Must synchronize system clocks with other systems and system components | At least two NTP sources chosen by the institution (see Adaptations) |
| V-202112 | SRG-APP-000395-NDM-000347 | CAT II | Must authenticate time sources with cryptographic authentication | NTP symmetric key authentication, or Network Time Security (NTS) where supported |

### SNMP

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-202111 | SRG-APP-000395-NDM-000310 | CAT II | Must authenticate SNMP messages using a keyed-hash message authentication code (HMAC) | SNMP version 3 with authentication and privacy (authPriv), using SHA-2 and AES (see Adaptations) |

### Configuration and software

| Group ID | SRG ID | Severity | Requirement | Setting in this profile |
|---|---|---|---|---|
| V-202136 | SRG-APP-000516-NDM-000340 | CAT II | Must back up system-level information when changes occur | Configuration copied to a protected backup after each change |
| V-202047 | SRG-APP-000131-NDM-000243 | CAT II | Must verify the digital signature of software and patches before installation | Signature of the software image verified before installation |
| V-256777 | SRG-APP-000457-NDM-000352 | CAT II | Must install security-relevant firmware updates within 30 days | Security updates installed within 30 days of release |
| V-278996 | SRG-APP-001035-NDM-000340 | CAT I | Hardware and software must be a version supported by the vendor | Hardware and software within vendor support |

## Adaptations

- V-202111, V-202117, and V-202118: The SRG asks for FIPS-validated cryptography. The profile asks for current strong algorithms, which is what PCI DSS requires.
  - Institutions subject to U.S. federal requirements should use FIPS-validated modules.
- V-264294: Multifactor authentication is enforced by the authentication server, for example with a one-time code from a separate device, instead of a U.S. Department of Defense PKI card.
- V-264307 and V-202112: The institution chooses its authoritative time sources, instead of a U.S. Department of Defense time server.

## Requirements not selected

| Category | Reason | Group IDs |
|---|---|---|
| FIPS-validated cryptography | These requirements need FIPS-validated modules. PCI DSS requires strong cryptography but does not require FIPS validation. Institutions subject to U.S. federal requirements should apply them. | V-202072, V-202077 |
| U.S. federal notice banner and configuration guidance | The banner text is the U.S. Department of Defense notice, and V-216508 refers to Department of Defense configuration guides. Institutions display their own legal notice and follow this profile with the vendor guide. | V-202020, V-202021, V-216508 |
| U.S. Department of Defense PKI and certificate logon | Administrative logon uses the authentication server with multifactor authentication (V-264294). Certificate logon is an alternative that institutions may adopt. | V-237779, V-237780, V-237781, V-264303, V-264305, V-202139 |
| Local password composition | The only local account is the account of last resort, with the minimum length of V-202057. Named administrator accounts follow the password policy of the authentication server. | V-202059, V-202060, V-202061, V-202062, V-202063, V-264299, V-264301 |
| Account life cycle auditing | Administrator accounts live in the authentication server, which records their creation, change, and removal. The device keeps only the account of last resort. | V-202013, V-202014, V-202015, V-202016, V-202087, V-202088, V-202121, V-202122 |
| Audit record content | These requirements define the fields of each record. Current devices meet them with their standard log format, so the profile keeps the requirements on what is logged and where it is sent. | V-202025, V-202029, V-202030, V-202031, V-202032, V-202033, V-202034, V-202035, V-202039, V-202103, V-202125, V-202126 |
| Audit protection, storage, and alerting | Records are sent to central log servers (V-213467), where they are protected and retained. Alerting belongs to the detection work planned for Phase 2. | V-202040, V-202041, V-202042, V-202043, V-202044, V-202098, V-202100, V-264293 |
| Session identifiers and logout | These are handled by the management software of the device and are not part of its configuration. | V-202075, V-202076, V-202085, V-202086 |
| Covered by selected requirements | Each is met by one of the selected requirements on roles, configuration access, authentication, encrypted sessions, logging, or time. | V-202028, V-202048, V-202054, V-202055, V-202091, V-202092, V-202094, V-202105, V-202106, V-202107, V-202116, V-202120, V-202127, V-202131, V-264295, V-264308 |
| Other | These depend on values or processes defined by each institution, or on the traffic role of the device, outside the management scope of version 1.0. | V-202115, V-202119, V-202137, V-202140 |

## Sources

- Defense Information Systems Agency. *Network Device Management Security Requirements Guide*, Version 5, Release 5, 2026.
- National Institute of Standards and Technology. *Security and Privacy Controls for Information Systems and Organizations*, NIST SP 800-53 Revision 5, 2020.

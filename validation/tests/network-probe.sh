#!/bin/bash
# One network probe of the validation tests. It runs on a reference instance
# through AWS Systems Manager (copied there by run-network-tests.sh) and makes
# a single connection attempt. Nothing is changed on the instance.
#
# Usage: network-probe.sh <probe id> <kind> <host> <port>
#   tcp              opens a TCP connection
#   http             sends an HTTP request without any credential
#   https-issued     HTTPS with the client certificate issued to the vendor
#   https-none       HTTPS without a client certificate
#   https-untrusted  HTTPS with a certificate from another issuer
#
# Prints one line: PROBE|id|observed|detail|start|end (Unix time).
# Observed values: open, blocked, refused, "http <code>", tls-rejected,
# server-not-trusted, error.
set -uo pipefail

id="$1" kind="$2" host="$3" port="$4"
tls=/opt/ocir/tls
start="$(date -u +%s)"
observed=error
detail=""

tcp_probe() {
  local err rc
  err="$(timeout 5 bash -c "exec 3<>/dev/tcp/$host/$port" 2>&1)"
  rc=$?
  if [ "$rc" -eq 0 ]; then
    observed=open detail="connected"
  elif [ "$rc" -eq 124 ]; then
    observed=blocked detail="no answer in 5 seconds"
  elif [[ $err == *refused* ]]; then
    observed=open detail="connection refused by the host (the path is open)"
  else
    observed=blocked detail="$err"
  fi
}

curl_probe() {
  local errfile code rc
  errfile="$(mktemp)"
  code="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 5 --max-time 10 "$@" 2>"$errfile")"
  rc=$?
  detail="$(head -c 300 "$errfile")"
  rm -f "$errfile"
  case "$rc" in
    0) observed="http $code" detail="response received" ;;
    7) observed=refused ;;
    28) observed=blocked ;;
    60) observed="server-not-trusted" ;;
    *) if [[ $kind == https-* ]]; then observed="tls-rejected"; fi ;;
  esac
}

case "$kind" in
  tcp) tcp_probe ;;
  http) curl_probe "http://$host:$port/" ;;
  https-issued)
    curl_probe --cacert "$tls/ca.crt" --cert "$tls/client.crt" --key "$tls/client.key" "https://$host:$port/"
    ;;
  https-none) curl_probe --cacert "$tls/ca.crt" "https://$host:$port/" ;;
  https-untrusted)
    curl_probe --cacert "$tls/ca.crt" --cert "$tls/untrusted-client.crt" \
      --key "$tls/untrusted-client.key" "https://$host:$port/"
    ;;
  *) detail="unknown probe kind $kind" ;;
esac

end="$(date -u +%s)"
detail="${detail//[$'\r\n|,"']/ }"
echo "PROBE|$id|$observed|$detail|$start|$end"

# Keeps the probes apart in time, so each one can be matched to its own
# entries in the boundary proxy log.
sleep 2

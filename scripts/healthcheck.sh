#!/usr/bin/env bash
# First-line troubleshooting checks, the same ones you'd run by hand on a Linux box.
# Usage: scripts/healthcheck.sh [host] [port ...]     e.g. scripts/healthcheck.sh localhost 8000 9090 3000
# Exit code = number of failed checks (0 means everything passed).

HOST="${1:-localhost}"
shift || true
PORTS=("${@:-8000 9090 9093 3000}")
read -r -a PORTS <<< "${PORTS[*]}"
FAILS=0

pass() { printf "  %-6s %s\n" "PASS" "$1"; }
fail() { printf "  %-6s %s\n" "FAIL" "$1"; FAILS=$((FAILS + 1)); }

echo "== DNS: does the name resolve to an IP address?"
if IP=$(getent hosts "$HOST" | awk '{print $1; exit}') && [ -n "$IP" ]; then
  pass "$HOST -> $IP"
else
  fail "$HOST does not resolve"
fi

echo "== Ports: is something listening?"
for p in "${PORTS[@]}"; do
  if timeout 2 bash -c "</dev/tcp/$HOST/$p" 2>/dev/null; then pass "port $p open"; else fail "port $p closed"; fi
done

echo "== HTTP: does the app answer, and with which status code?"
CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 "http://$HOST:8000/health" || true)
if [ "$CODE" = "200" ]; then pass "GET /health -> $CODE"; else fail "GET /health -> ${CODE:-no answer}"; fi

echo "== Disk: how full is / ?"
USED=$(df -P / | awk 'NR==2 {gsub("%", "", $5); print $5}')
if [ "$USED" -lt 90 ]; then pass "/ is ${USED}% used"; else fail "/ is ${USED}% used (90% or more)"; fi

echo "== Memory: how much is available?"
AVAIL_PCT=$(free | awk '/^Mem:/ {printf "%d", $7 * 100 / $2}')
if [ "$AVAIL_PCT" -ge 10 ]; then pass "${AVAIL_PCT}% memory available"; else fail "only ${AVAIL_PCT}% memory available"; fi

echo "== Load: 1-minute load average vs CPU count"
LOAD=$(cut -d' ' -f1 /proc/loadavg); CPUS=$(nproc)
pass "load ${LOAD} on ${CPUS} CPUs"

echo
if [ "$FAILS" -eq 0 ]; then echo "All checks passed."; else echo "$FAILS check(s) failed. See docs/runbooks for what to do next."; fi
exit "$FAILS"

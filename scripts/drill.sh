#!/usr/bin/env bash
# Alert drill, run by CI after `docker compose up`: break the app, check the alert fires, fix it,
# check the alert clears, and write what happened to site/report.json.
set -euo pipefail
PROM="http://localhost:9090"; AM="http://localhost:9093"; APP="http://localhost:8000"
OUT="${1:-site/report.json}"
mkdir -p "$(dirname "$OUT")"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
active() { curl -s "$AM/api/v2/alerts?active=true&silenced=false&inhibited=false" | jq -r --arg a "$1" '[.[] | select(.labels.alertname == $a)] | length'; }
wait_for() {   # wait_for <description> <seconds> <command...>
  local what="$1" limit="$2"; shift 2; local start=$SECONDS
  until "$@"; do
    if (( SECONDS - start > limit )); then echo "timed out waiting for: $what" >&2; return 1; fi
    sleep 2
  done
  echo $(( SECONDS - start ))
}
targets_up() { [ "$(curl -s "$PROM/api/v1/targets" | jq '[.data.activeTargets[] | select(.health == "up")] | length')" = "3" ]; }
app_ok() { curl -sf -o /dev/null "$APP/health"; }
fired() { [ "$(active "$1")" -ge 1 ]; }
cleared() { [ "$(active "$1")" = "0" ]; }

started=$(now)
t_targets=$(wait_for "all 3 scrape targets up" 120 targets_up)
echo "all targets up after ${t_targets}s"
scripts/healthcheck.sh localhost 8000 9090 9093 3000 9100 > /tmp/health.txt || true
cat /tmp/health.txt

echo "--- drill 1: stop the app"
stopped_at=$(now); docker compose stop app >/dev/null
t_down_fire=$(wait_for "AppDown to fire" 120 fired AppDown); echo "AppDown fired after ${t_down_fire}s"
docker compose start app >/dev/null; wait_for "app healthy" 60 app_ok >/dev/null
t_down_clear=$(wait_for "AppDown to clear" 180 cleared AppDown); echo "AppDown cleared after ${t_down_clear}s"

echo "--- drill 2: half of the requests fail"
curl -s -X POST "$APP/admin/chaos?error_rate=0.5" >/dev/null
errors_at=$(now)
( end=$((SECONDS + 150)); while [ $SECONDS -lt $end ]; do curl -s -o /dev/null "$APP/api/orders"; sleep 0.05; done ) &
traffic=$!
t_err_fire=$(wait_for "HighErrorRate to fire" 150 fired HighErrorRate); echo "HighErrorRate fired after ${t_err_fire}s"
err_pct=$(curl -s "$PROM/api/v1/query" --data-urlencode 'query=100*sum(rate(http_requests_total{status=~"5.."}[1m]))/sum(rate(http_requests_total[1m]))' | jq -r '.data.result[0].value[1] | tonumber | . * 10 | round / 10')
curl -s -X POST "$APP/admin/chaos?error_rate=0" >/dev/null
t_err_clear=$(wait_for "HighErrorRate to clear" 240 cleared HighErrorRate); echo "HighErrorRate cleared after ${t_err_clear}s"
kill $traffic 2>/dev/null || true

rules=$(curl -s "$PROM/api/v1/rules" | jq '[.data.groups[].rules[] | {name: .name, state: .state}]')
jq -n --arg started "$started" --arg stopped "$stopped_at" --arg errors "$errors_at" --arg finished "$(now)" \
   --argjson t_targets "$t_targets" --argjson t_down_fire "$t_down_fire" --argjson t_down_clear "$t_down_clear" \
   --argjson t_err_fire "$t_err_fire" --argjson t_err_clear "$t_err_clear" --arg err_pct "$err_pct" \
   --arg health "$(cat /tmp/health.txt)" --argjson rules "$rules" '{
     started: $started, finished: $finished,
     targets_up_after_s: $t_targets,
     drills: [
       {name: "App stopped", alert: "AppDown", broke_at: $stopped, fired_after_s: $t_down_fire, cleared_after_fix_s: $t_down_clear},
       {name: "Half of requests failing", alert: "HighErrorRate", broke_at: $errors, error_rate_pct: ($err_pct|tonumber), fired_after_s: $t_err_fire, cleared_after_fix_s: $t_err_clear}
     ],
     healthcheck: $health, rules: $rules }' > "$OUT"
echo "report written to $OUT"

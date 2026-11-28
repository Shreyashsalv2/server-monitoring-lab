#!/usr/bin/env bash
# Break the app on purpose, to watch the alerts fire.
# Usage: scripts/break_app.sh stop|start|errors|calm
set -euo pipefail
APP="http://localhost:8000"
case "${1:-}" in
  stop)   docker compose stop app ;;                                   # -> AppDown fires after ~15 s
  start)  docker compose start app ;;
  errors) curl -s -X POST "$APP/admin/chaos?error_rate=0.5"; echo
          echo "Sending traffic for 90 s (half of it will fail)..."      # -> HighErrorRate fires after ~30 s
          end=$((SECONDS + 90)); while [ $SECONDS -lt $end ]; do curl -s -o /dev/null "$APP/api/orders"; sleep 0.1; done ;;
  calm)   curl -s -X POST "$APP/admin/chaos?error_rate=0"; echo ;;
  *)      echo "usage: $0 stop|start|errors|calm"; exit 2 ;;
esac

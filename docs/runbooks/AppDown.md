# Runbook: AppDown (critical)

**What it means:** Prometheus could not scrape the app for 15 seconds. Users are probably getting errors or timeouts.

## Check (in this order)
1. Is the container running? `docker compose ps app`
2. Did it crash? `docker compose logs --tail=100 app` (look for a Python traceback or "out of memory").
3. Is the port open and answering? `scripts/healthcheck.sh localhost 8000`, or `curl -i http://localhost:8000/health`.
4. Is the machine itself healthy? On the Grafana "Service overview" dashboard, check CPU, memory and disk.

## Fix
- Container stopped or crashed: `docker compose start app` (or `docker compose up -d app`), then watch `docker compose logs -f app`.
- Crashed because the disk is full or memory ran out: follow DiskAlmostFull or HighCPU first.
- After a bad deploy: roll back to the previous image and restart.

## Escalate
If it isn't back within 10 minutes, or it keeps crashing after a restart, escalate to the on-call senior engineer. Include the logs and the time it started.

## Afterwards
Record the incident with `docs/incident-template.md`: start and end time, impact, cause, fix, follow-ups.

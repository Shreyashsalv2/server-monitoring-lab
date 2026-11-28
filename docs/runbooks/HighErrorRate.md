# Runbook: HighErrorRate (warning)

**What it means:** more than 5% of requests returned a 5xx error for 30 seconds.

## Check
1. On the Grafana "Error rate (%)" panel: when did it start, and is it still rising?
2. Which endpoint? "Requests per second" breaks traffic down by path.
3. App logs: `docker compose logs --since=10m app | grep -i error`.
4. Did anything change just before (a deploy or a config change)?
5. Is a dependency down? Check databases and external APIs the endpoint calls.

## Fix
- Caused by a recent change: roll back.
- One endpoint is failing: if it's not critical, disable or route around it, then investigate.
- In this lab, a drill turned errors on: `scripts/break_app.sh calm`.

## Escalate
If errors stay above 5% for 15 minutes, or customers are reporting failures, escalate with the panel screenshot and the log lines.

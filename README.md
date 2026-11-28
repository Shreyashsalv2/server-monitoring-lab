# server-monitoring-lab

Monitoring a small web app on Linux with **Prometheus, Grafana and Alertmanager**, all started by **Docker Compose**. Four alerts each have an **SOP runbook**, two **Bash** scripts handle first-line troubleshooting and fault injection, and **CI** runs an alert drill: it breaks the app on purpose and checks that the alerts fire and then clear.

**Live drill report:** https://server-monitoring-lab.vercel.app

[![CI](https://github.com/Shreyashsalv2/server-monitoring-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/Shreyashsalv2/server-monitoring-lab/actions/workflows/ci.yml)

![Live drill report](docs/screenshot.png)

## What's inside
| Piece | What it does |
|---|---|
| `app/` | A small Python (Flask) app. `/metrics` reports request counts by path and status code, plus response times. `/admin/chaos` makes a share of requests fail, for drills. |
| Prometheus | Scrapes the app, node-exporter and itself every 5 s, and evaluates the alert rules in `prometheus/alerts.yml`. |
| node-exporter | Linux host metrics: CPU, memory, disk, load. |
| Alertmanager | Receives firing alerts and groups them. In a real team it would notify email, Slack or PagerDuty. |
| Grafana | A provisioned "Service overview" dashboard: app up, requests per second, error rate, p95 response time, CPU, memory, disk free. |
| `docs/runbooks/` | One SOP per alert: what it means, what to check (in order), how to fix it, when to escalate. |
| `docs/incident-template.md` | How to record an incident: impact, timeline, cause, fix, follow-ups. |
| `scripts/healthcheck.sh` | Checks DNS resolution, open ports, HTTP status, disk usage, available memory and load. The exit code is the number of failed checks. |
| `scripts/break_app.sh` | `stop`, `start`, `errors` or `calm`: break the app to watch alerts fire. |
| `scripts/drill.sh` | The CI alert drill. It writes `site/report.json`, which the live page shows. |

## Alerts
| Alert | Fires when |
|---|---|
| AppDown (critical) | `up{job="app"} == 0` for 15 s |
| HighErrorRate | 5xx responses are over 5% of requests for 30 s |
| HighCPU | CPU above 80% for 2 minutes |
| DiskAlmostFull | under 10% free on `/` for 5 minutes |

## Run it
```bash
docker compose up -d --build
# app http://localhost:8000 · Prometheus :9090 · Alertmanager :9093 · Grafana :3000 (dashboard "Service overview")
scripts/healthcheck.sh localhost
scripts/break_app.sh stop      # watch AppDown fire at http://localhost:9093, then:
scripts/break_app.sh start
docker compose down
```

## CI
Every push runs two jobs on GitHub Actions (Ubuntu).
1. **checks:** app unit tests (pytest), ShellCheck on the scripts, `promtool check config` (including the alert rules) and `amtool check-config`.
2. **drill:**
   - starts the whole stack
   - checks Grafana loaded the dashboard
   - runs the health checks
   - stops the app until AppDown fires, then restarts it until it clears
   - makes half the requests fail until HighErrorRate fires, then fixes it until it clears
   - publishes the timings as the live report

## License
MIT

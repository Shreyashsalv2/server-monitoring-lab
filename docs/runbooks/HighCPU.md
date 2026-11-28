# Runbook: HighCPU (warning)

**What it means:** the machine's CPU has been above 80% for 2 minutes, and responses will slow down.

## Check
1. Which process? `top` (press `P` to sort by CPU) or `ps aux --sort=-%cpu | head`.
2. Which container? `docker stats --no-stream`.
3. Is traffic higher than usual? Check the Grafana "Requests per second" panel.
4. Is there a runaway job, such as a backup, a cron task or an infinite loop?

## Fix
- A runaway process that shouldn't be running: stop it (`kill <pid>`, or stop its container).
- Real traffic growth: tell the senior engineer; the fix is more instances or a bigger machine.

## Escalate
If it lasts more than 15 minutes, or response time (the p95 panel) is rising.

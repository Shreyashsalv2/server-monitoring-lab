# Runbook: DiskAlmostFull (warning)

**What it means:** less than 10% free space on `/` for 5 minutes. At 0% the apps and databases start failing.

## Check
1. How full? `df -h /`
2. What's big? `sudo du -xh / --max-depth=2 2>/dev/null | sort -h | tail -20`
3. Usual suspects: logs (`/var/log`), old Docker images (`docker system df`), core dumps, backups.

## Fix (safe first)
- Old Docker images and stopped containers: `docker image prune` (ask before `docker system prune -a`).
- Big logs: compress or rotate them (`sudo journalctl --vacuum-time=7d`). Don't delete a log a process still has open.
- Anything you're unsure about: don't delete it; escalate.

## Escalate
If you can't get above 15% free safely, the disk needs resizing.

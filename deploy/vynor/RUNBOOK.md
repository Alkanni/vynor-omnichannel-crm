# Pilot runbook

All commands run on the VPS in `/opt/vynor-pilot`.

## Everyday commands

```bash
scripts/healthcheck.sh                        # one-screen status; exit code 0 = healthy
docker compose ps                             # container states
docker compose logs --since 30m rails         # web/app log (also: sidekiq, caddy, postgres)
docker compose logs --since 30m sidekiq | grep -E 'ERROR|FATAL'
ls -lh /var/backups/vynor-pilot | tail        # latest backups
df -h /                                       # disk
```

Log access: the Rails and Sidekiq logs contain the Telegram bot token until the hardening fix lands. Only give
server access to named administrators, and don't paste raw log excerpts into chats or tickets. Container logs rotate
automatically (5 × 20 MB per service).

## Incidents

### Site down or "502" in the browser
1. `scripts/healthcheck.sh` and `docker compose ps`: which service is not running?
2. `docker compose logs --since 15m <service>` for the reason.
3. `docker compose up -d` restarts anything stopped. If rails keeps restarting after an upgrade, see **Rollback**.
4. Certificate errors: `docker compose logs caddy | grep -i acme`. Usually DNS changed or ports 80/443 are blocked.

### Telegram messages don't arrive
1. Send a test message to the bot yourself.
2. Webhook status (the token appears in this URL; run it in a private terminal, not a shared log):
   `read -rs T; curl -s "https://api.telegram.org/bot$T/getWebhookInfo"; unset T`.
   Check `url` is `https://<domain>/webhooks/telegram/...` and look at `last_error_message`.
3. If the URL is wrong or missing, re-save the token through the API (TELEGRAM.md §5). That runs `setWebhook` again.
4. `docker compose logs --since 15m sidekiq | grep -i telegram` for processing errors.

### Agent replies show "Failed"
Hover the warning icon for the reason. "bot was blocked by the user" is the customer's choice; nothing to fix.
Other errors: check sidekiq logs and the webhook status above.

### Emails (invites, password resets) not received
`docker compose logs --since 30m sidekiq | grep -iE 'smtp|mail'`. Check the SMTP_* values in `.env`, the provider dashboard,
and SPF/DKIM. After editing `.env`: `docker compose up -d rails sidekiq`.

### Disk almost full
`docker system df`, then `docker image prune` (removes unused images, not data). Check `/var/backups/vynor-pilot`
retention (`BACKUP_KEEP_DAYS`). Never run `docker compose down -v` or `docker volume rm`: those delete the database and files.

### Suspected bot token leak
Follow TELEGRAM.md §5 right away (revoke in BotFather, set the new token through the API, send a test message).

### Suspected account compromise
Super Admin → Users: reset the password of the affected user, check their access tokens, and review recent
conversations they handled. Rotate the super admin password.

## Upgrade

```bash
# build machine
/home/acgix/vynor-pilot/scripts/ship-image.sh <new-commit> deploy@VPS_IP
# VPS
scripts/upgrade.sh vynor/chatwoot:main-<new-commit-short>
```
`upgrade.sh` backs up first, switches the image, runs migrations, restarts and runs the health check.
Upgrade outside working hours, and tell the team beforehand.

## Rollback
- **No database migrations in the new version** (check with `git diff --stat <old>..<new> -- db/migrate` on the build
  machine): `scripts/upgrade.sh "$(grep ^PREVIOUS_IMAGE= .env | cut -d= -f2)"`.
- **With migrations:** switch back to the previous image, then restore the backup that `upgrade.sh` made just before the upgrade:
  ```bash
  sed -i "s#^CHATWOOT_IMAGE=.*#CHATWOOT_IMAGE=$(grep ^PREVIOUS_IMAGE= .env | cut -d= -f2)#" .env
  scripts/restore.sh <timestamp-of-pre-upgrade-backup> --yes
  ```
  Messages received between the upgrade and the restore are lost from the CRM (customers still have them in Telegram).

## Restore after data loss
`scripts/restore.sh <timestamp> --yes` (timestamps: `ls /var/backups/vynor-pilot`). It needs the same `.env`
(encryption keys) as when the backup was made; restore `.env` from the password manager first if the server was rebuilt.

## Rebuild on a new VPS
README phases 1–2 with the **old `.env` from the password manager** (not `gen-env.sh`), ship the same image,
copy the latest backup files into `/var/backups/vynor-pilot`, start postgres and redis with `docker compose up -d postgres redis`,
run `scripts/restore.sh <timestamp> --yes`, point DNS at the new IP, then run `scripts/healthcheck.sh`.

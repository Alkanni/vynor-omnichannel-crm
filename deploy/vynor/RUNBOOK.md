# VYNOR runbook

All commands run on the server in the kit directory (`/opt/vynor/deploy/vynor` when installed as in README).

## Everyday commands

```bash
scripts/healthcheck.sh                        # one-screen status; exit code 0 = healthy
docker compose ps                             # container states
docker compose logs --since 30m rails         # web/app log (also: sidekiq, caddy, postgres)
docker compose logs --since 30m sidekiq | grep -E 'ERROR|FATAL'
ls -lh /var/backups/vynor | tail              # latest backups
df -h /                                       # disk
cat logs/deploy-history.log                   # upgrades and rollbacks
```

Log access: application logs contain customer messages and contact details. Only give server access to named
administrators, and don't paste raw log excerpts into chats or tickets. Container logs rotate automatically
(5 × 20 MB per service).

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
   Check `url` is `https://<domain>/webhooks/telegram` and look at `last_error_message`.
3. If the URL is wrong or missing, re-save the token through the API (TELEGRAM.md §5). That runs `setWebhook` again.
4. `docker compose logs --since 15m sidekiq | grep -i telegram` for processing errors.

### Agent replies show "Failed"
Hover the warning icon for the reason. "bot was blocked by the user" is the customer's choice; nothing to fix.
Other errors: check sidekiq logs and the webhook status above.

### Emails (invites, password resets) not received
`docker compose logs --since 30m sidekiq | grep -iE 'smtp|mail'`. Check the SMTP_* values in `.env`, the provider dashboard,
and SPF/DKIM. After editing `.env`: `docker compose up -d rails sidekiq`.

### AI Agent doesn't answer
Super Admin → AI Request Logs (when `AI_AGENT_REQUEST_LOG_ENABLED` is on) shows each AI request and its error. Check
the Captain endpoint, key and model in Super Admin → Settings → Captain, and that the agent is trained and connected
to the inbox.

### Disk almost full
`docker system df`, then `docker image prune` (removes unused images, not data; keep the image in `PREVIOUS_IMAGE`
for rollback). Check `/var/backups/vynor` retention (`BACKUP_KEEP_DAYS`). Never run `docker compose down -v` or
`docker volume rm`: those delete the database and files.

### Suspected bot token leak
Follow TELEGRAM.md §5 right away (revoke in BotFather, set the new token through the API, send a test message).

### Suspected account compromise
Super Admin → Users: reset the password of the affected user, check their access tokens, and review recent
conversations they handled. Rotate the super admin password.

## Upgrade

Every push to `main` publishes `ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>` (README "Images"). To move to a
newer commit:

```bash
git pull --ff-only                            # updates the kit itself (scripts, compose, docs)
scripts/upgrade.sh ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>
```

`upgrade.sh` pulls the image, backs up, switches `CHATWOOT_IMAGE` (the old one goes to `PREVIOUS_IMAGE`), runs
migrations, restarts rails and sidekiq, runs the health check and appends a line to `logs/deploy-history.log`.
Upgrade outside working hours, and tell the team beforehand. Before upgrading, check whether the new version adds
migrations, because that decides the rollback:

```bash
git diff --stat <current-sha7>..<new-sha7> -- db/migrate   # in any clone with full history
```

The AI Agent product catalog migrations (`20261203000000` to `20261212000000`) have their own preparation, checks,
and rollback: [docs/ai-agent-product-catalog-rollout.md](../../docs/ai-agent-product-catalog-rollout.md).

### Changes to docker-compose.yaml
`git pull` updates the file, but each container keeps the settings it was created with until it is recreated.
`upgrade.sh` recreates rails and sidekiq. For a change to another service, or to apply one without an upgrade, run
`docker compose up -d`, which recreates only the services whose settings changed. A kit that is not a git checkout
(such as an install made with the earlier pilot kit) gets the change copied into its own `docker-compose.yaml` by hand.
`docker compose config <service>` shows the settings compose will use, `docker-compose.override.yaml` included.

For example, sidekiq has 40 s to stop (`stop_grace_period`), so an AI Agent reply being generated during a restart is
finished or put back in the queue instead of lost. After recreating sidekiq, check the running container:

```bash
docker inspect -f '{{.Config.StopTimeout}}' "$(docker compose ps -q sidekiq)"   # 40; <no value> = Docker's default 10 s
```

A recreate stops the old container with its old settings (10 s for sidekiq before this setting), so apply it outside
busy hours, like an upgrade.

## Rollback
- **No database migrations in the new version:** `scripts/upgrade.sh "$(grep ^PREVIOUS_IMAGE= .env | cut -d= -f2)"`.
- **With migrations:** the old image may not work with the new schema. Switch back to the previous image, then restore
  the backup that `upgrade.sh` made just before the upgrade:
  ```bash
  sed -i "s#^CHATWOOT_IMAGE=.*#CHATWOOT_IMAGE=$(grep ^PREVIOUS_IMAGE= .env | cut -d= -f2)#" .env
  scripts/restore.sh <timestamp-of-pre-upgrade-backup> --yes
  ```
  Messages received between the upgrade and the restore are lost from the CRM. An additive migration (new tables or
  columns only) can instead be rolled back with `docker compose exec rails bundle exec rails db:migrate:down VERSION=<version>`
  before `upgrade.sh <previous image>`; check the migration first.

## Restore after data loss
`scripts/restore.sh <timestamp> --yes` (timestamps: `ls /var/backups/vynor`). It needs the same `.env`
(encryption keys) as when the backup was made; restore `.env` from the password manager first if the server was rebuilt.

## Move to a new server
1. New server: README steps 2 and 3, but put the **old `.env` from the password manager** in the kit directory
   instead of running `gen-env.sh`. Check three lines in it: `CHATWOOT_IMAGE` must be a
   `ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>` tag of the commit the old server runs (an install from the
   earlier pilot kit used `vynor/chatwoot:main-<sha7>`; the same `<sha7>` works if GHCR has it, which is true for
   commits since the publish workflow was added; otherwise upgrade the old server first or use `scripts/ship-image.sh`),
   `BACKUP_DIR=/var/backups/vynor`,
   and `DOMAIN`/`FRONTEND_URL` if the address changes.
2. Old server: `scripts/backup.sh`, then copy the newest `db-<timestamp>.dump` and `storage-<timestamp>.tgz` into
   `/var/backups/vynor` on the new server (`rsync` or `scp`).
3. New server: `docker pull <CHATWOOT_IMAGE>`, `docker compose up -d postgres redis`, then
   `scripts/restore.sh <timestamp> --yes`. To move to a newer version as well, run `scripts/upgrade.sh <newer image>`
   afterwards, so the migrations run.
4. Point DNS at the new IP, wait for the certificate, and run `scripts/healthcheck.sh`. Re-save each Telegram bot
   token through the API (TELEGRAM.md §5) if the domain changed, so the webhook follows.
5. Stop the old stack (`docker compose stop`) only after the new one receives messages.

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
migrations, restarts rails and sidekiq, runs the health check and appends a line to `logs/deploy-history.log`. When
the backup fails (the off-site copy included), it stops before changing anything. Follow the release checklist below
for every upgrade.

The AI Agent product catalog migrations (`20261203000000` to `20261212000000`) have their own preparation, checks,
and rollback: [docs/ai-agent-product-catalog-rollout.md](../../docs/ai-agent-product-catalog-rollout.md).

### Release checklist
Keep the outputs: they go into the deploy note (step 8).

1. **Ready.** The "Run Chatwoot CE spec" and "Publish VYNOR image" runs for the commit are green on `main`. List the
   changes and what needs more than an image switch, in any clone with full history:
   ```bash
   git log --oneline <current-sha7>..<new-sha7>
   git diff --stat <current-sha7>..<new-sha7> -- db/migrate Gemfile.lock deploy/vynor
   ```
   A migration decides the rollback (see **Rollback**). A lossy one (its PR says HIGH in Review Notes) needs the dump its
   PR names, taken right before the upgrade. A change under `deploy/vynor` (compose, `.env.example`, scripts) is applied
   to the kit first (see "Changes to docker-compose.yaml").
2. **Tell the team.** The person in charge posts a short note in the team group: what changes, and that the app
   restarts for about a minute. There is no fixed window: upgrade at a quiet time unless the fix is urgent.
3. **Nothing else running.** `pgrep -af 'scripts/(upgrade|backup).sh|pg_dump'` prints nothing.
4. **Counts before.**
   ```bash
   docker compose exec -T rails bundle exec rails runner \
     'puts({contacts: Contact.count, conversations: Conversation.count, messages: Message.count, bookings: Booking.count}.to_json)'
   ```
5. **The image is the commit you mean.**
   ```bash
   IMAGE=ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>
   docker pull "$IMAGE" && docker image inspect -f '{{index .RepoDigests 0}}' "$IMAGE"   # digest as in the Publish run log
   docker run --rm --entrypoint cat "$IMAGE" /app/.git_sha                                 # the full commit SHA
   ```
6. **Upgrade.** This kit: `SKIP_PULL=1 scripts/upgrade.sh "$IMAGE"`. An install from the earlier pilot kit (images named
   `vynor/chatwoot:main-<sha7>`): `docker tag "$IMAGE" vynor/chatwoot:main-<sha7>`, then
   `SKIP_PULL=1 scripts/upgrade.sh vynor/chatwoot:main-<sha7>`.
7. **Check.** The health check at the end of `upgrade.sh` is all `OK`; the counts of step 4 are the same;
   `docker compose logs --since 10m rails sidekiq | grep -E 'ERROR|FATAL'` finds nothing and
   `docker compose logs --since 10m rails | grep -c 'Completed 5'` prints 0; `/app/login` answers 200 and an API call
   without a token 401; what the release changed works.
8. **Record.** `upgrade.sh` adds a line to `logs/deploy-history.log`. Post one comment on the pinned deploy log issue
   ([#427](https://github.com/Alkanni/vynor-omnichannel-crm/issues/427)) with the from → to image, every issue the
   release includes as `#<n>`, the runs of step 1, the digest, the backup name, the migrations, the checks of step 7 and
   the rollback command. GitHub links that comment from each issue it names, so those issues need no note of their own.
9. **If something is wrong,** see **Rollback**.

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

A recreate stops the old container with its old settings (10 s for sidekiq before this setting), so apply it at a
quiet time, like an upgrade.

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

When the local backups are gone too, take them from the off-site bucket (README "Off-site backups"). It needs
`backup.env` in the kit directory (restore it from the password manager on a rebuilt server). Put the age private key
from the password manager in a file only you can read, then:

```bash
scripts/fetch-offsite.sh --list                              # timestamps in the bucket
scripts/fetch-offsite.sh <timestamp> ~/age.key               # downloads and decrypts into BACKUP_DIR
scripts/restore.sh <timestamp> --yes
shred -u ~/age.key
```

## Move to a new server
1. New server: README steps 2 and 3, but put the **old `.env` (and `backup.env`, if used) from the password manager**
   in the kit directory instead of running `gen-env.sh`. Check three lines in it: `CHATWOOT_IMAGE` must be a
   `ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>` tag of the commit the old server runs (an install from the
   earlier pilot kit used `vynor/chatwoot:main-<sha7>`; the same `<sha7>` works if GHCR has it, which is true for
   commits since the publish workflow was added; otherwise upgrade the old server first or use `scripts/ship-image.sh`),
   `BACKUP_DIR=/var/backups/vynor`,
   and `DOMAIN`/`FRONTEND_URL` if the address changes.
2. Old server: `scripts/backup.sh`, then copy the newest `db-<timestamp>.dump` and `storage-<timestamp>.tgz` into
   `/var/backups/vynor` on the new server (`rsync` or `scp`). If the old server is gone, fetch the newest off-site copy
   on the new server instead (see "Restore after data loss").
3. New server: `docker pull <CHATWOOT_IMAGE>`, `docker compose up -d postgres redis`, then
   `scripts/restore.sh <timestamp> --yes`. To move to a newer version as well, run `scripts/upgrade.sh <newer image>`
   afterwards, so the migrations run.
4. Point DNS at the new IP, wait for the certificate, and run `scripts/healthcheck.sh`. Re-save each Telegram bot
   token through the API (TELEGRAM.md §5) if the domain changed, so the webhook follows.
5. Stop the old stack (`docker compose stop`) only after the new one receives messages.

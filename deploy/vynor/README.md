# VYNOR — install and run on one server

Everything needed to run VYNOR Omnichannel CRM (this repository: Chatwoot CE plus AI Agent, Bookings, product catalog,
promotions, WhatsApp campaign tracking and the other VYNOR features) on one Ubuntu server with Docker.

| Item | Choice |
|---|---|
| Hosting | One Ubuntu 22.04/24.04 server (2 vCPU, 4 GB RAM, 40 GB SSD minimum), your own domain, automatic HTTPS (Caddy + Let's Encrypt) |
| App image | `ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>`, built and published from every push to `main` by [`publish_vynor_image.yml`](../../.github/workflows/publish_vynor_image.yml). Nothing is built on the server. |
| Services | caddy (only public ports 80/443) → rails, sidekiq, postgres 16 + pgvector, redis 7.4 |
| Data safety | Daily database + file backups, 14-day retention, optional encrypted off-site copy, tested restore |

Companion documents: [CHECKLIST.md](CHECKLIST.md) (go-live checklist), [RUNBOOK.md](RUNBOOK.md) (operations, upgrade,
rollback, incidents), [TELEGRAM.md](TELEGRAM.md) (Telegram bot setup), [preset/README.md](preset/README.md)
(load the company's VYNOR setup into a new install).

The Linux installer under `deployment/` (`cwctl`) and the upstream `chatwoot/chatwoot` images install upstream Chatwoot
without the VYNOR features. Use this kit instead.

---

## 1. What you need

| # | Item | Notes |
|---|---|---|
| 1 | Server with Ubuntu 22.04 or 24.04 | Any provider. Public IPv4. |
| 2 | SSH access with a key | A sudo user. Password-only login is not enough for the hardening step. |
| 3 | Domain + DNS | An `A` record such as `crm.yourcompany.id` → the server IP. Set it early; DNS can take time. |
| 4 | SMTP account | For agent invites, password resets and notifications. Use a transactional provider; check SPF/DKIM for the sender domain. |
| 5 | Password manager entry | Store the generated `.env` there. Its encryption keys are needed to read restored data. |
| 6 | AI provider keys | An OpenAI-compatible endpoint and key for the AI Agent; optionally embedding and web search keys. You enter them in the app, never in files or chat. |
| 7 | (Optional) backup target | An S3-compatible bucket (Cloudflare R2, Backblaze B2, AWS S3, ...) for encrypted off-site copies ("Off-site backups"), or another server reachable by `rsync` over SSH. |

## 2. Prepare the server (once)

```bash
# on the server, as the sudo user
sudo apt-get update && sudo apt-get install -y git
git clone --depth 1 https://github.com/Alkanni/vynor-omnichannel-crm.git /tmp/vynor-kit
sudo /tmp/vynor-kit/deploy/vynor/scripts/bootstrap-vps.sh
sudo usermod -aG docker "$USER"   # log out and back in afterwards
```

`bootstrap-vps.sh` installs Docker from Docker's apt repository, enables the firewall (SSH, 80, 443 only), fail2ban,
automatic security updates and a 2 GB swap file, and creates `/var/backups/vynor`. It does not touch SSH settings. After
confirming key login works in a second session, set `PasswordAuthentication no` and `PermitRootLogin no` in
`/etc/ssh/sshd_config`, then `sudo systemctl reload ssh`.

## 3. Get the kit and configure

```bash
sudo install -d -o "$USER" -g "$USER" /opt/vynor
git clone --depth 1 https://github.com/Alkanni/vynor-omnichannel-crm.git /opt/vynor
cd /opt/vynor/deploy/vynor
DOMAIN=crm.yourcompany.id ACME_EMAIL=ops@yourcompany.id scripts/gen-env.sh
nano .env      # fill MAILER_SENDER_EMAIL, SMTP_*; optionally BACKUP_REMOTE
```

`gen-env.sh` writes fresh secrets and sets `CHATWOOT_IMAGE` to the image built from the commit you cloned
(`main-<first 7 characters of git rev-parse HEAD>`). That image appears on GHCR about 20–30 minutes after the commit
lands on `main`. Copy `.env` into your password manager now.

## 4. Deploy

```bash
cd /opt/vynor/deploy/vynor && scripts/deploy.sh
```

It checks that DNS points at the server, pulls the images, prepares the database (`db:chatwoot_prepare` loads the full
schema on an empty database, or runs pending migrations), starts everything, waits for HTTPS and runs
`scripts/healthcheck.sh`. On a first deploy the only expected `WARN` is "no database backup in the last 26 hours".

**Create the super admin right away (step 5.1).** Until then, anyone who opens the site can create it.

Then schedule backups and health checks (`crontab -e`, as the same user):

```cron
15 2 * * * /opt/vynor/deploy/vynor/scripts/backup.sh >> /opt/vynor/deploy/vynor/logs/backup.log 2>&1
*/5 * * * * /opt/vynor/deploy/vynor/scripts/healthcheck.sh > /opt/vynor/deploy/vynor/logs/health.log 2>&1 || logger -t vynor "healthcheck failed"
```

(Run `mkdir -p /opt/vynor/deploy/vynor/logs` once first.) Also add an external uptime monitor (e.g. UptimeRobot,
Better Stack) on `https://crm.yourcompany.id/api`. It is the only alert that still works when the whole server is down.

### Off-site backups

The daily backups stay on this server, so losing the server loses them too. `backup.sh` can also stream each backup to
S3-compatible object storage. It encrypts each file on this server with [age](https://age-encryption.org) for a public
key. The private key that decrypts it lives only in the password manager, so neither the storage provider nor anyone
who reads this server's files can open the copies. The bucket settings live in `backup.env`, which only the backup
scripts read: docker compose passes all of `.env` to the app containers, and they must not hold the bucket key. `age`
and `rclone` run in a small image that the scripts build from `backup-tools/` on first use; nothing is installed on
the server.

Set it up once:

1. Create a bucket and an access key that can only read and write objects in that bucket. Add a lifecycle rule that
   deletes objects after 30 days: the kit does not prune the copies. If the provider offers object versioning or object
   lock, turn it on for the same 30 days, so a leaked key cannot delete or replace the copies.
2. Create the key pair, and store everything it prints in the password manager:
   ```bash
   docker build -q -t vynor-backup-tools backup-tools && docker run --rm vynor-backup-tools age-keygen
   ```
3. `install -m 600 backup.env.example backup.env`, then fill in the `BACKUP_S3_*` lines and set `BACKUP_AGE_RECIPIENT`
   to the public key (`age1...`). Store a copy of `backup.env` in the password manager too. Never put the private key
   (`AGE-SECRET-KEY-1...`) on the server.
4. Run `scripts/backup.sh`. Its last line ends with "encrypted copies in the bucket", and `scripts/fetch-offsite.sh --list`
   shows the two new `.age` files. From then on, `scripts/healthcheck.sh` warns when no copy reached the bucket for a day.
5. Test a restore from the bucket once, in a test install with the same `.env` and `backup.env` (RUNBOOK "Restore after
   data loss").

When the upload fails, `backup.sh` exits with an error and keeps the local backup, and an upgrade stops before changing
anything; an unreachable bucket can take a few minutes to fail. A kit that is not a git checkout needs `backup-tools/`,
`backup.env.example` and the changed `scripts/` copied in by hand.

### Behind an existing reverse proxy

If another proxy already owns ports 80/443 on the server, copy `docker-compose.override.example.yaml` to
`docker-compose.override.yaml` and follow the comments in it. The kit's Caddy is then not started and `healthcheck.sh`
only checks the services that run.

### Trying it on a local machine

No domain needed: Caddy serves `localhost` with its own local certificate authority.

```bash
DOMAIN=localhost ACME_EMAIL=ops@example.com scripts/gen-env.sh
sed -i 's#^FRONTEND_URL=.*#FRONTEND_URL=https://localhost:8443#' .env
printf 'HTTP_PORT=8080\nHTTPS_PORT=8443\n' >> .env
SKIP_DNS_CHECK=1 scripts/deploy.sh
```

Your browser and `curl` don't trust that certificate authority, so the health check reports the `/api` line as `FAIL`
until you trust it (`docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt .`, then for example
`CURL_CA_BUNDLE=root.crt scripts/healthcheck.sh`). Remove a test install with `docker compose down -v`, which deletes
its data.

## 5. Set up the app

1. **Super admin and account.** Open `https://crm.yourcompany.id`. It redirects to the first-run form
   (`/installation/onboarding`). Create the super admin and the first account, and leave "subscribe to updates"
   unchecked (otherwise the name, company and email go to Chatwoot Hub). Store the login in the password manager.
2. **VYNOR setup.** Choose one:
   - **Load the company preset** (recommended for this company's own installs): follow
     [preset/README.md](preset/README.md). It fills the Captain settings except the API keys, enables the account
     features, and creates the AI Agent with its knowledge, products and promotions. Then continue with step 5 below.
   - **Configure from scratch:** steps 3 and 4.
3. **AI settings.** Super Admin (`/super_admin`) → **Settings** → **Captain** (the settings icon next to Captain, or
   `/super_admin/app_config?config=captain`):

   | Setting | What to enter |
   |---|---|
   | `CAPTAIN_OPEN_AI_ENDPOINT`, `CAPTAIN_OPEN_AI_API_KEY` | OpenAI-compatible endpoint and key used by the AI Agent |
   | `CAPTAIN_OPEN_AI_MODEL`, `AI_AGENT_MODELS` | Default model, and the models offered in each AI Agent's settings |
   | `AI_AGENT_EMBEDDING_ENDPOINT`, `AI_AGENT_EMBEDDING_API_KEY`, `AI_AGENT_EMBEDDING_MODEL`, `AI_AGENT_EMBEDDING_MAX_DISTANCE` | Knowledge search (embeddings). Without an embedding model, knowledge search falls back to keywords. |
   | `AI_AGENT_WEB_SEARCH_PROVIDER`, `AI_AGENT_WEB_SEARCH_API_KEY`, `AI_AGENT_WEB_SEARCH_MONTHLY_BUDGET` | Optional web search for agents that enable it |
   | `AI_AGENT_REQUEST_LOG_ENABLED`, `AI_AGENT_REQUEST_LOG_MASK_PII` | Request log, viewed in Super Admin → **AI Request Logs** |
   | `AI_AGENT_PRODUCT_CURRENCY`, `AI_AGENT_PROMOTION_OFFER_MAX_DISTANCE` | Currency for product prices; how close a promotion must match before the agent offers it |

   Some settings ask for a restart of the web and worker processes after saving: `docker compose restart rails sidekiq`.
4. **Account features.** Super Admin → **Settings** → **Account features**: **Enable** Bookings and WhatsApp Campaign
   (both start disabled), and any other feature you use. A single account can also be changed in Super Admin →
   Accounts → the account → **Edit**.
5. **Account basics.** In the app: account name, language, timezone (e.g. Asia/Jakarta) and business hours; invite the
   agents (by email through SMTP; `Administrator` only for people who manage settings); teams, labels, canned responses.
6. **Inboxes.** Settings → Inboxes → Add Inbox for each channel (Telegram: [TELEGRAM.md](TELEGRAM.md); WhatsApp,
   website widget, email, ...). The preset never includes inboxes, because each one needs its own credentials.
7. **AI Agent.** Sidebar → **AI Agent**: create an agent (or open the preset one), fill Behavior, add knowledge
   (text, website, files, Q&A), **Products** and **Promotions**, press **Train**, try it in **Playground**, then connect
   it to an inbox in its settings.

Check that these open without errors: AI Agent (with Playground, Products, Promotions), Bookings, Campaigns →
WhatsApp, Super Admin → AI Request Logs, Super Admin → Settings (Captain, Account features).

## 6. Acceptance test, upgrades and incidents

- Before real customers: the scenarios in [CHECKLIST.md](CHECKLIST.md#5-acceptance-test).
- Upgrade and rollback: [RUNBOOK.md](RUNBOOK.md#upgrade).
- Move an existing install to a new server: [RUNBOOK.md](RUNBOOK.md#move-to-a-new-server). It needs the old `.env`
  (same encryption keys), not a new one from `gen-env.sh`.

## Images

[`publish_vynor_image.yml`](../../.github/workflows/publish_vynor_image.yml) builds `docker/Dockerfile` for
`linux/amd64` on a GitHub-hosted runner, checks that `/app/.git_sha` in the image is the commit it built, and pushes:

| Tag | When |
|---|---|
| `main-<sha7>` | Every push to `main` |
| `latest` | The newest `main` commit. Pin `main-<sha7>` in `.env` instead, so upgrades stay deliberate. |
| `dev-<sha7>` | A manual run of the workflow on another branch (testing before merge) |

Find a commit's image with `docker pull ghcr.io/alkanni/vynor-omnichannel-crm:main-<sha7>`, or in the repository's
**Packages** list on GitHub. A server that cannot reach `ghcr.io` can get the same image from a build machine with
`scripts/ship-image.sh <commit> <ssh-target>` (builds from a clone of this repository, copies it with
`docker save | ssh docker load`), then uses `SKIP_PULL=1` with `deploy.sh` or `upgrade.sh`.

## Known risks and limits

| Risk | Impact | Mitigation |
|---|---|---|
| The first-run form is open until the super admin exists | Someone could create the super admin first | Do step 5.1 right after `deploy.sh` finishes. |
| Single server, no high availability | Downtime during server or provider problems | Uptime monitor, daily backups, tested restore. |
| Backups stay on the same server unless off-site copies are set up | A lost server means lost backups | Set up "Off-site backups" (or `BACKUP_REMOTE`) and test a restore from it. |
| `.env` lost | Encrypted columns (e.g. channel tokens) in a restored database can't be read | Keep `.env` in the password manager. |

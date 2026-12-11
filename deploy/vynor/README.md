# Vynor CRM — real-world pilot kit

Everything needed to run the `vynor-omnichannel-crm` fork (Chatwoot CE v4.18.0 + AI Agent) on one VPS
for a controlled pilot: **internal team + a few real customers, Telegram as the first channel.**

| Item | Choice |
|---|---|
| Hosting | One Ubuntu VPS (2 vCPU, 4 GB RAM, 40 GB SSD minimum), your own domain, automatic HTTPS (Caddy + Let's Encrypt) |
| App version | `vynor/chatwoot:main-e6413ed` (fork `main` @ e6413ed), shipped with `scripts/ship-image.sh`, no image registry |
| Services | caddy (only public ports 80/443) → rails, sidekiq, postgres 16 + pgvector, redis 7.4 |
| Data safety | Daily database + file backups, 14-day retention, optional off-server copy, tested restore |
| First channel | Telegram bot (see [TELEGRAM.md](TELEGRAM.md)) |

Companion documents: [CHECKLIST.md](CHECKLIST.md) (go-live checklist), [RUNBOOK.md](RUNBOOK.md) (operations and incidents),
[TELEGRAM.md](TELEGRAM.md) (bot setup and limits).

This kit was dry-run end to end on 2026-10-23 on a local copy: `gen-env.sh`, `deploy.sh`, HTTPS through Caddy,
`healthcheck.sh`, `backup.sh` → `restore.sh` (data really restored), `upgrade.sh` + rollback. The Telegram channel was
verified against a Telegram API mock (connect, inbound text/photo, replies, image/PDF attachments, failure reporting).

---

## Phase 0 — What you need to provide

| # | Item | Notes |
|---|---|---|
| 1 | VPS with Ubuntu 22.04 or 24.04 | Any provider (e.g. IDCloudHost, Biznet Gio, DigitalOcean, Vultr). Public IPv4. |
| 2 | SSH access with a key | A sudo user. Password-only login is not enough for the hardening step. |
| 3 | Domain + DNS | An `A` record such as `crm.yourcompany.id` → the VPS IP. Set it early; DNS can take time. |
| 4 | SMTP account | For agent invites, password resets and notifications. Use a transactional provider; check SPF/DKIM for the sender domain. |
| 5 | Telegram bot token | Created by you in @BotFather (TELEGRAM.md). Enter it in the app yourself; don't paste it into chat or tickets. |
| 6 | Password manager entry | Store the generated `.env` there. Its encryption keys are needed to read restored data. |
| 7 | (Optional) backup target | Another server or storage reachable by `rsync` over SSH, for off-server copies. |

## Phase 1 — Prepare the VPS (once)

```bash
# on your machine
scp -r /home/acgix/vynor-pilot deploy@VPS_IP:/tmp/vynor-pilot
# on the VPS
sudo mv /tmp/vynor-pilot /opt/vynor-pilot && sudo chown -R "$USER": /opt/vynor-pilot
sudo /opt/vynor-pilot/scripts/bootstrap-vps.sh
sudo usermod -aG docker "$USER"   # log out and back in afterwards
```

`bootstrap-vps.sh` installs Docker from Docker's apt repository, enables the firewall (SSH, 80, 443 only), fail2ban,
automatic security updates and a 2 GB swap file. It does not touch SSH settings. After confirming key login works in a
second session, set `PasswordAuthentication no` and `PermitRootLogin no` in `/etc/ssh/sshd_config`, then `sudo systemctl reload ssh`.

## Phase 2 — Configure and ship the app

```bash
# on the VPS
cd /opt/vynor-pilot
DOMAIN=crm.yourcompany.id ACME_EMAIL=ops@yourcompany.id scripts/gen-env.sh
nano .env      # fill MAILER_SENDER_EMAIL, SMTP_*; optionally BACKUP_REMOTE
# on the build machine (this PC): builds or reuses the image for that commit, copies it over SSH and verifies it
/home/acgix/vynor-pilot/scripts/ship-image.sh e6413ed deploy@VPS_IP
```

Copy `.env` into your password manager now.

## Phase 3 — Deploy

```bash
cd /opt/vynor-pilot && scripts/deploy.sh
```

It checks that DNS points at the server, prepares the database, starts everything, waits for HTTPS and runs
`scripts/healthcheck.sh`. Then schedule backups and health checks (`crontab -e`):

```cron
15 2 * * * /opt/vynor-pilot/scripts/backup.sh >> /opt/vynor-pilot/logs/backup.log 2>&1
*/5 * * * * /opt/vynor-pilot/scripts/healthcheck.sh > /opt/vynor-pilot/logs/health.log 2>&1 || logger -t vynor "healthcheck failed"
```

(Run `mkdir -p /opt/vynor-pilot/logs` once first. The crontab belongs to the deploy user, which can't write to `/var/log`.)

Also add an external uptime monitor (e.g. UptimeRobot, Better Stack) on `https://crm.yourcompany.id/api`. It is the
only alert that still works when the whole VPS is down.

## Phase 4 — Set up the app

1. Open `https://crm.yourcompany.id`. It redirects to the first-run form. Create the **super admin** and leave
   "subscribe to updates" unchecked (otherwise the name, company and email go to Chatwoot Hub).
2. Account settings: name, language, timezone (Asia/Jakarta), business hours.
3. Agents: invite each team member (email invite via SMTP). Give `Administrator` only to people who manage settings.
4. Teams, labels, canned responses, and auto-assignment for the Telegram inbox.
5. Telegram inbox: follow [TELEGRAM.md](TELEGRAM.md).
6. Leave the AI Agent off for now. It needs your OpenAI key, and a fix for "first message ignores knowledge" is still in review.

## Phase 5 — Acceptance test before real customers

Run the scenarios in [CHECKLIST.md](CHECKLIST.md#5-acceptance-test) with two internal phones. Only invite real customers when all pass.

## Phase 6 — Pilot

- Week 1: internal team only (role-play customers). Week 2+: invite a few real customers through the bot link.
- Daily: glance at `scripts/healthcheck.sh` output, unanswered conversations, and the feedback list.
- Weekly: test a restore on a scratch copy if possible, review [RUNBOOK.md](RUNBOOK.md) incidents, and decide on the next channel.

## Known risks and limits during the pilot

| Risk | Impact | Mitigation now |
|---|---|---|
| Telegram bot token appears in Rails/Sidekiq logs (webhook path, job arguments) | Anyone who can read the logs could hijack the bot | Caddy access logs are off. Only admins get server access. Container logs rotate at 5×20 MB. If you suspect a leak, revoke the token in @BotFather (RUNBOOK). A code fix is being prepared separately. |
| Telegram webhook has no secret header check | Whoever knows the token can inject fake messages | Same as above: protect the token. |
| Single VPS, no high availability | Downtime during VPS or provider problems | Uptime monitor, daily backups, tested restore. Acceptable for a pilot. |
| Backups stay on the same server unless `BACKUP_REMOTE` is set | A lost VPS means lost backups | Set `BACKUP_REMOTE`, or download backups regularly. |
| AI Agent first-message bug (fix in review) | AI answers the first question without knowledge | AI stays off for the Telegram pilot. |

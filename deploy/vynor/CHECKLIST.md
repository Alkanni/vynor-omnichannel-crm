# Pilot go-live checklist

Owner: **You** = business owner/admin, **Ops** = whoever runs the server (can be Claude with your SSH access).
Tick in order; don't skip a section's gate.

## 1. Prerequisites (README phase 0)
- [ ] You: VPS ordered (Ubuntu 22.04/24.04, ≥2 vCPU, ≥4 GB RAM, ≥40 GB SSD, public IPv4)
- [ ] You: SSH key access for a sudo user handed to Ops
- [ ] You: domain chosen, `A` record → VPS IP (check with `dig +short crm.yourcompany.id`)
- [ ] You: SMTP provider account, sender domain with SPF/DKIM set
- [ ] You: Telegram bot created in @BotFather, description/about/photo set, groups disabled (TELEGRAM.md §1)
- [ ] You: password manager vault ready for `.env` and the super admin login
- [ ] You: privacy notice text for pilot customers (what is stored, who sees it, how to ask for deletion)

## 2. Server (README phases 1–3)
- [ ] Ops: `bootstrap-vps.sh` done; `ufw status` shows only 22, 80, 443
- [ ] Ops: SSH password login and root login disabled, key login re-tested in a new session
- [ ] Ops: `.env` generated, SMTP filled, `.env` stored in the password manager
- [ ] Ops: image shipped (`ship-image.sh` printed "OK … is commit …")
- [ ] Ops: `deploy.sh` finished with all `OK` lines (only the "no backup yet" WARN is expected)
- [ ] Ops: first manual `backup.sh` succeeded; cron entries for backup and health check installed
- [ ] Ops: external uptime monitor on `https://<domain>/api` alerting to a phone/email
- [ ] Ops: `BACKUP_REMOTE` set, or a weekly download of `/var/backups/vynor-pilot` agreed
- **Gate:** `scripts/healthcheck.sh` exits 0 and `https://<domain>` shows a valid certificate in the browser.

## 3. App setup (README phase 4)
- [ ] You: super admin created ("subscribe to updates" unchecked); login stored in the password manager
- [ ] You: Super Admin → check that account signup stays disabled (`ENABLE_ACCOUNT_SIGNUP=false`)
- [ ] You: account name, timezone Asia/Jakarta, business hours
- [ ] You: agents invited; each one received the invite email and set a password (proves SMTP works)
- [ ] You: teams, labels, canned responses for common questions
- [ ] You: Telegram inbox connected (TELEGRAM.md §2), agents assigned, auto-assignment on
- [ ] You: greeting / out-of-office message set if wanted
- **Gate:** every agent can log in, and the Telegram inbox shows under Inboxes.

## 4. Security review
- [ ] Server access limited to named admins; nobody shares the super admin login
- [ ] Bot token only in BotFather and the CRM (not in chat, tickets or screenshots)
- [ ] Agents use strong passwords; administrators enable 2FA in their profile if available
- [ ] You know the token-leak procedure (TELEGRAM.md §5) and the rollback procedure (RUNBOOK.md)

## 5. Acceptance test
Use two internal phones (A = customer, B = second customer) and two agents. All must pass before real customers are invited.

| # | Scenario | Expected | Pass |
|---|---|---|---|
| 1 | Phone A: open the bot link, Start, "Halo" | Conversation appears in real time; contact name and @username correct | [ ] |
| 2 | Phone A sends a photo with a caption | Photo and caption visible to the agent | [ ] |
| 3 | Agent 1 replies with text, then bold text | Phone A receives both; bold rendered | [ ] |
| 4 | Agent 1 sends an image and a PDF | Both arrive on phone A | [ ] |
| 5 | Phone B starts a chat at the same time | Separate conversation, auto-assigned per the rules | [ ] |
| 6 | Agent 1 assigns to agent 2 and adds a label and private note | Agent 2 notified; note not visible on phone A | [ ] |
| 7 | Agent resolves; phone A writes again | New or reopened conversation per inbox setting | [ ] |
| 8 | Phone A blocks the bot; agent replies | Message marked Failed with the reason | [ ] |
| 9 | Agent logs in on mobile browser | Usable; replies work | [ ] |
| 10 | Ops runs `backup.sh`, then restores it on a scratch copy (or in a maintenance window) | Conversations from steps 1–8 present after restore | [ ] |
- **Gate:** all rows pass. Note any failure in the feedback log before deciding.

## 6. Go-live (soft launch)
- [ ] Week 1: internal team only; collect feedback daily
- [ ] Decide on the customer list (5–20 trusted customers) and send them the bot link plus the privacy note
- [ ] Agree response-time expectations and working hours with the team
- [ ] Define the stop criteria: e.g. data loss, repeated downtime over 1 h, or messages not arriving → pause and fix

## 7. Exit / scale decision (end of pilot)
- [ ] Review: response times, missed conversations, incidents, agent feedback, customer feedback
- [ ] Decide on the next channel (WhatsApp, website widget, email) and on the AI Agent (after its fix lands)
- [ ] Decide on production hardening: bigger VPS or managed DB, off-site backups, monitoring/alerting, staging environment

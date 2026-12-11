# VYNOR preset

`data/` is a snapshot of the production VYNOR setup. Load it into a new install so you don't have to configure everything again by hand:

- **System settings:** the Super Admin → Captain values that are not secrets (models, endpoint, embedding model, web search provider and budget, request log, product currency, promotion offer distance), plus the account's locale, auto-resolve settings, and enabled features (Bookings, WhatsApp Campaign, …).
- **AI Agent configuration:** behavior, business scope policy and its replies, limits, web search, context expansion, booking conditions, fields, templates and status messages, and promotion offers. Also the account's labels and canned responses.
- **Business content:** knowledge sources (text, Q&A, website content, and uploaded files), product options, products with their variants and images (archived ones included), and promotions.

The repository is public, so anyone can read everything in `data/`. The preset never contains:

| Not included | Do this after the import |
|---|---|
| Secrets: Captain, embedding, and web search API keys, `.env` values | Fill them in Super Admin → Settings → Captain |
| Inboxes (each channel needs its own token, e.g. the Telegram bot token) | Create the inboxes, then connect them in the AI Agent's settings |
| AI Agent integrations (e.g. Google Sheets) | Connect them again from the AI Agent's settings |
| Users and agents, teams, automation rules, macros | Invite the team and recreate them as needed |
| Contacts, conversations, messages, bookings, campaigns, reply traces, request logs | Never copied. To move a whole install with its data, restore a database backup instead |
| Knowledge embeddings | Rebuilt automatically by indexing after the import |

## Load the preset into a new install

The preset ships inside the application image at `/app/deploy/vynor/preset/data`. Run these steps once the install is up (`db:chatwoot_prepare` done):

1. Open `/installation/onboarding` and create the super admin and the account.
2. Recommended: fill the API keys in Super Admin → Settings → Captain first, so indexing can start right after the import.
3. Run the import into that account (the onboarding account is usually `1`), replacing `rails` with your Rails container or service:

   ```bash
   docker compose exec rails bundle exec rails vynor:preset:import ACCOUNT_ID=1
   ```

4. If you skipped step 2, fill the API keys now, then open each AI Agent and press **Train**.
5. Create the inboxes and connect them to the AI Agent (see the table above).

The import runs in one transaction. If the account already has an AI Agent with the same name as one in the preset, it stops with an error and writes nothing, so running it twice is safe. It replaces the Captain values, the account's enabled features, and labels or canned responses with the same title or short code. Everything else in the account is left alone.

## Refresh the preset from production

The export only reads the database. Run it where the production data lives, using an image that contains this code:

```bash
docker compose exec rails bundle exec rails vynor:preset:export ACCOUNT_ID=1 AGENT_IDS=5 DIR=/tmp/vynor-preset
docker compose cp rails:/tmp/vynor-preset ./vynor-preset
```

`AGENT_IDS` is a comma-separated list. `DIR` must be missing or empty. Replace `data/` with the new export in a pull request. Before you push, check the diff for secrets and personal data: once a branch is pushed to this public repository, its content is published.

## Layout

```text
data/
  preset.yml                    installation configs, account settings and features, labels, canned responses, agent list
  agents/<agent-name>/
    agent.yml                   AI Agent settings; labels referenced by title
    knowledge.yml               knowledge sources
    catalog.yml                 product options, products (variants nested), promotions with the SKUs they link
    files/                      uploaded knowledge files and product images
```

Code: `lib/vynor/preset/` (`Vynor::Preset::Exporter`, `Vynor::Preset::Importer`) and `lib/tasks/vynor_preset.rake`.

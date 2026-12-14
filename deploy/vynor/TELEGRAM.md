# Telegram channel — setup and limits

## 1. Create the bot (you, in the Telegram app)

1. Open **@BotFather** → `/newbot`.
2. Name: what customers see, e.g. `Toko Vynor CS`. Username: must end in `bot`, e.g. `tokovynor_cs_bot`.
3. BotFather replies with the **bot token** (`123456789:AA...`). Treat it like a password: it gives full control of the bot.
   Don't paste it into chat, email, tickets or screenshots.
4. Recommended BotFather settings:
   - `/setdescription`: shown before a customer presses Start. Say that this is customer service,
     that messages are handled by your team, and link your privacy notice.
   - `/setabouttext`: a short line, e.g. "Layanan pelanggan Toko Vynor".
   - `/setuserpic`: your logo.
   - `/setjoingroups` → **Disable**, so the bot can't be added to groups (the CRM is for 1-to-1 chats).

## 2. Connect it in the CRM

Only after the server is live on HTTPS (Telegram refuses plain-HTTP webhooks):

1. **Settings → Inboxes → Add Inbox → Telegram**, paste the bot token, **Create Telegram Channel**.
   - The field shows the token in plain text, so make sure nobody is watching or recording the screen.
   - "Bot token invalid token" means the token is wrong or was revoked.
2. Add the agents who handle Telegram, then finish.
3. Behind the scenes the CRM calls Telegram `getMe`, then `setWebhook` to `https://<your domain>/webhooks/telegram` with a random
   `secret_token`. Telegram sends that secret in a header with every update, and the CRM rejects updates without it.
4. Inbox settings: enable auto-assignment, and set a greeting / out-of-office message if wanted.

## 3. Check it (two phones)

| Step | Expected |
|---|---|
| Open `https://t.me/<bot username>` on phone A, press **Start**, send "Halo" | New conversation within seconds; contact named from the Telegram profile, with `@username` |
| Send a photo with a caption | Photo and caption appear in the conversation |
| Agent replies with **bold** text | Phone A receives it with bold formatting |
| Agent sends an image and a PDF | Both arrive on phone A (the reply text arrives as a separate message) |
| Phone A blocks the bot, agent replies | The message is marked **Failed** with "bot was blocked by the user" |
| Resolve, then phone A writes again | A new conversation, or a reopened one, depending on the inbox setting |

## 4. Limits agents should know

- **The bot can't start a conversation.** Customers must message the bot first (press Start). Share the `t.me/` link or a QR code.
- **No delivery or read receipts.** "Sent" means Telegram accepted the message, not that the customer read it.
- Text sent together with an attachment arrives as a separate message, not as the caption.
- Customers without a username show only their display name; the CRM can't see phone numbers unless the customer shares a contact.
- Group chats are not supported here (keep `/setjoingroups` disabled).

## 5. If the token leaks

The CRM has no screen for changing a Telegram inbox's token, but the API supports it (tested 2026-10-23: the webhook
is re-registered with the new token and messages keep flowing into the same inbox and conversations).

1. In @BotFather: `/mybots` → your bot → **API Token** → **Revoke current token**. Telegram issues a new token and the old one stops working.
2. In the CRM, as an administrator: **Profile settings → Access Token**, copy your API access token. Note the account ID
   and the Telegram inbox ID from the URL of the inbox settings page (`/app/accounts/<account>/settings/inboxes/<inbox>`).
3. On a trusted machine (not shared shell history), run:

   ```bash
   read -rs NEW_TOKEN   # paste the new bot token, press Enter
   read -rs API_TOKEN   # paste your CRM access token, press Enter
   curl -fsS -X PATCH "https://crm.yourcompany.id/api/v1/accounts/<account>/inboxes/<inbox>" \
     -H "api_access_token: $API_TOKEN" -H 'Content-Type: application/json' \
     -d "{\"channel\":{\"bot_token\":\"$NEW_TOKEN\"}}" > /dev/null && echo updated
   unset NEW_TOKEN API_TOKEN
   ```
4. **Send a test message to the bot from a phone and check it arrives.** Unlike the first setup, an update does not
   re-check the token, so a mistyped token is saved without an error and the inbox silently stops receiving messages.

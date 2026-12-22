# Generated inventory coverage

Mechanical inventory, not a claim that every function was behaviorally verified.

| Review group | Source files | Catalog |
|---|---:|---|
| identity | 404 | [Source catalog](source-identity.md) |
| ai | 79 | [Source catalog](source-ai.md) |
| bookings | 13 | [Source catalog](source-bookings.md) |
| catalog | 40 | [Source catalog](source-catalog.md) |
| messaging | 1083 | [Source catalog](source-messaging.md) |
| frontend | 4633 | [Source catalog](source-frontend.md) |
| data | 229 | [Source catalog](source-data.md) |
| runtime | 413 | [Source catalog](source-runtime.md) |

Schema: **112 tables**, **12 explicit foreign-key declarations**.

| Table | Domain | Dictionary |
|---|---|---|
| `access_tokens` | identity | [access_tokens](data-identity.md#access-tokens) |
| `account_saml_settings` | legacy | [account_saml_settings](data-legacy.md#account-saml-settings) |
| `account_users` | identity | [account_users](data-identity.md#account-users) |
| `accounts` | identity | [accounts](data-identity.md#accounts) |
| `action_mailbox_inbound_emails` | framework | [action_mailbox_inbound_emails](data-framework.md#action-mailbox-inbound-emails) |
| `active_storage_attachments` | framework | [active_storage_attachments](data-framework.md#active-storage-attachments) |
| `active_storage_blobs` | framework | [active_storage_blobs](data-framework.md#active-storage-blobs) |
| `active_storage_variant_records` | framework | [active_storage_variant_records](data-framework.md#active-storage-variant-records) |
| `agent_bot_inboxes` | automation | [agent_bot_inboxes](data-automation.md#agent-bot-inboxes) |
| `agent_bots` | automation | [agent_bots](data-automation.md#agent-bots) |
| `agent_capacity_policies` | legacy | [agent_capacity_policies](data-legacy.md#agent-capacity-policies) |
| `agent_sessions` | identity | [agent_sessions](data-identity.md#agent-sessions) |
| `ai_agent_inboxes` | ai | [ai_agent_inboxes](data-ai.md#ai-agent-inboxes) |
| `ai_agent_integrations` | ai | [ai_agent_integrations](data-ai.md#ai-agent-integrations) |
| `ai_agent_knowledge_chunks` | ai | [ai_agent_knowledge_chunks](data-ai.md#ai-agent-knowledge-chunks) |
| `ai_agent_knowledge_sources` | ai | [ai_agent_knowledge_sources](data-ai.md#ai-agent-knowledge-sources) |
| `ai_agent_product_imports` | catalog | [ai_agent_product_imports](data-catalog.md#ai-agent-product-imports) |
| `ai_agent_product_options` | catalog | [ai_agent_product_options](data-catalog.md#ai-agent-product-options) |
| `ai_agent_products` | catalog | [ai_agent_products](data-catalog.md#ai-agent-products) |
| `ai_agent_promotion_products` | catalog | [ai_agent_promotion_products](data-catalog.md#ai-agent-promotion-products) |
| `ai_agent_promotions` | catalog | [ai_agent_promotions](data-catalog.md#ai-agent-promotions) |
| `ai_agent_reply_traces` | ai | [ai_agent_reply_traces](data-ai.md#ai-agent-reply-traces) |
| `ai_agent_request_logs` | ai | [ai_agent_request_logs](data-ai.md#ai-agent-request-logs) |
| `ai_agent_takeovers` | ai | [ai_agent_takeovers](data-ai.md#ai-agent-takeovers) |
| `ai_agents` | ai | [ai_agents](data-ai.md#ai-agents) |
| `applied_slas` | legacy | [applied_slas](data-legacy.md#applied-slas) |
| `article_embeddings` | legacy | [article_embeddings](data-legacy.md#article-embeddings) |
| `articles` | content | [articles](data-content.md#articles) |
| `assignment_policies` | channels | [assignment_policies](data-channels.md#assignment-policies) |
| `attachments` | conversations | [attachments](data-conversations.md#attachments) |
| `audits` | platform | [audits](data-platform.md#audits) |
| `automation_rule_pending_executions` | automation | [automation_rule_pending_executions](data-automation.md#automation-rule-pending-executions) |
| `automation_rules` | automation | [automation_rules](data-automation.md#automation-rules) |
| `bookings` | bookings | [bookings](data-bookings.md#bookings) |
| `calls` | legacy | [calls](data-legacy.md#calls) |
| `campaign_recipients` | automation | [campaign_recipients](data-automation.md#campaign-recipients) |
| `campaigns` | automation | [campaigns](data-automation.md#campaigns) |
| `canned_responses` | automation | [canned_responses](data-automation.md#canned-responses) |
| `captain_assistant_responses` | legacy | [captain_assistant_responses](data-legacy.md#captain-assistant-responses) |
| `captain_assistants` | legacy | [captain_assistants](data-legacy.md#captain-assistants) |
| `captain_custom_tools` | legacy | [captain_custom_tools](data-legacy.md#captain-custom-tools) |
| `captain_documents` | legacy | [captain_documents](data-legacy.md#captain-documents) |
| `captain_faq_observations` | legacy | [captain_faq_observations](data-legacy.md#captain-faq-observations) |
| `captain_faq_suggestions` | legacy | [captain_faq_suggestions](data-legacy.md#captain-faq-suggestions) |
| `captain_inboxes` | legacy | [captain_inboxes](data-legacy.md#captain-inboxes) |
| `captain_message_reports` | legacy | [captain_message_reports](data-legacy.md#captain-message-reports) |
| `captain_scenarios` | legacy | [captain_scenarios](data-legacy.md#captain-scenarios) |
| `categories` | content | [categories](data-content.md#categories) |
| `channel_api` | channels | [channel_api](data-channels.md#channel-api) |
| `channel_email` | channels | [channel_email](data-channels.md#channel-email) |
| `channel_facebook_pages` | channels | [channel_facebook_pages](data-channels.md#channel-facebook-pages) |
| `channel_instagram` | channels | [channel_instagram](data-channels.md#channel-instagram) |
| `channel_line` | channels | [channel_line](data-channels.md#channel-line) |
| `channel_sms` | channels | [channel_sms](data-channels.md#channel-sms) |
| `channel_telegram` | channels | [channel_telegram](data-channels.md#channel-telegram) |
| `channel_tiktok` | channels | [channel_tiktok](data-channels.md#channel-tiktok) |
| `channel_twilio_sms` | channels | [channel_twilio_sms](data-channels.md#channel-twilio-sms) |
| `channel_twitter_profiles` | channels | [channel_twitter_profiles](data-channels.md#channel-twitter-profiles) |
| `channel_web_widgets` | channels | [channel_web_widgets](data-channels.md#channel-web-widgets) |
| `channel_whatsapp` | channels | [channel_whatsapp](data-channels.md#channel-whatsapp) |
| `companies` | legacy | [companies](data-legacy.md#companies) |
| `contact_inboxes` | conversations | [contact_inboxes](data-conversations.md#contact-inboxes) |
| `contacts` | conversations | [contacts](data-conversations.md#contacts) |
| `conversation_outcomes` | legacy | [conversation_outcomes](data-legacy.md#conversation-outcomes) |
| `conversation_participants` | conversations | [conversation_participants](data-conversations.md#conversation-participants) |
| `conversations` | conversations | [conversations](data-conversations.md#conversations) |
| `copilot_messages` | legacy | [copilot_messages](data-legacy.md#copilot-messages) |
| `copilot_threads` | legacy | [copilot_threads](data-legacy.md#copilot-threads) |
| `csat_survey_responses` | automation | [csat_survey_responses](data-automation.md#csat-survey-responses) |
| `custom_attribute_definitions` | platform | [custom_attribute_definitions](data-platform.md#custom-attribute-definitions) |
| `custom_filters` | platform | [custom_filters](data-platform.md#custom-filters) |
| `custom_roles` | legacy | [custom_roles](data-legacy.md#custom-roles) |
| `dashboard_apps` | platform | [dashboard_apps](data-platform.md#dashboard-apps) |
| `data_import_errors` | imports | [data_import_errors](data-imports.md#data-import-errors) |
| `data_import_items` | imports | [data_import_items](data-imports.md#data-import-items) |
| `data_import_mappings` | imports | [data_import_mappings](data-imports.md#data-import-mappings) |
| `data_imports` | imports | [data_imports](data-imports.md#data-imports) |
| `email_templates` | automation | [email_templates](data-automation.md#email-templates) |
| `folders` | content | [folders](data-content.md#folders) |
| `inbox_assignment_policies` | channels | [inbox_assignment_policies](data-channels.md#inbox-assignment-policies) |
| `inbox_capacity_limits` | legacy | [inbox_capacity_limits](data-legacy.md#inbox-capacity-limits) |
| `inbox_members` | channels | [inbox_members](data-channels.md#inbox-members) |
| `inboxes` | channels | [inboxes](data-channels.md#inboxes) |
| `installation_configs` | platform | [installation_configs](data-platform.md#installation-configs) |
| `integrations_hooks` | platform | [integrations_hooks](data-platform.md#integrations-hooks) |
| `labels` | platform | [labels](data-platform.md#labels) |
| `leaves` | identity | [leaves](data-identity.md#leaves) |
| `macros` | automation | [macros](data-automation.md#macros) |
| `mentions` | conversations | [mentions](data-conversations.md#mentions) |
| `messages` | conversations | [messages](data-conversations.md#messages) |
| `notes` | conversations | [notes](data-conversations.md#notes) |
| `notification_settings` | reporting | [notification_settings](data-reporting.md#notification-settings) |
| `notification_subscriptions` | reporting | [notification_subscriptions](data-reporting.md#notification-subscriptions) |
| `notifications` | reporting | [notifications](data-reporting.md#notifications) |
| `platform_app_permissibles` | platform | [platform_app_permissibles](data-platform.md#platform-app-permissibles) |
| `platform_apps` | platform | [platform_apps](data-platform.md#platform-apps) |
| `platform_banners` | platform | [platform_banners](data-platform.md#platform-banners) |
| `portals` | content | [portals](data-content.md#portals) |
| `portals_members` | content | [portals_members](data-content.md#portals-members) |
| `related_categories` | content | [related_categories](data-content.md#related-categories) |
| `reporting_events` | reporting | [reporting_events](data-reporting.md#reporting-events) |
| `reporting_events_rollups` | reporting | [reporting_events_rollups](data-reporting.md#reporting-events-rollups) |
| `sla_events` | legacy | [sla_events](data-legacy.md#sla-events) |
| `sla_policies` | legacy | [sla_policies](data-legacy.md#sla-policies) |
| `taggings` | platform | [taggings](data-platform.md#taggings) |
| `tags` | platform | [tags](data-platform.md#tags) |
| `team_members` | identity | [team_members](data-identity.md#team-members) |
| `teams` | identity | [teams](data-identity.md#teams) |
| `user_sessions` | identity | [user_sessions](data-identity.md#user-sessions) |
| `users` | identity | [users](data-identity.md#users) |
| `webhooks` | platform | [webhooks](data-platform.md#webhooks) |
| `working_hours` | channels | [working_hours](data-channels.md#working-hours) |

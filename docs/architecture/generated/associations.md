# ORM associations

Lexical declarations from app/models; not physical foreign keys. Multiline options are shown in source. `optional: true`, conditions and scopes can alter cardinality.

| Model source | Association declaration |
|---|---|
| [app/models/access_token.rb](../../../app/models/access_token.rb#L20) | `belongs_to :owner, polymorphic: true` |
| [app/models/account.rb](../../../app/models/account.rb#L65) | `has_many :account_users, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L66) | `has_many :agent_bot_inboxes, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L67) | `has_many :agent_bots, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L68) | `has_many :ai_agents, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L69) | `has_many :api_channels, dependent: :destroy_async, class_name: '::Channel::Api'` |
| [app/models/account.rb](../../../app/models/account.rb#L70) | `has_many :articles, dependent: :destroy_async, class_name: '::Article'` |
| [app/models/account.rb](../../../app/models/account.rb#L71) | `has_many :assignment_policies, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L72) | `has_many :automation_rules, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L73) | `has_many :bookings, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L74) | `has_many :automation_rule_pending_executions, dependent: :delete_all` |
| [app/models/account.rb](../../../app/models/account.rb#L75) | `has_many :macros, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L76) | `has_many :campaigns, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L77) | `has_many :canned_responses, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L78) | `has_many :categories, dependent: :destroy_async, class_name: '::Category'` |
| [app/models/account.rb](../../../app/models/account.rb#L79) | `has_many :contacts, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L80) | `has_many :conversations, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L81) | `has_many :csat_survey_responses, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L82) | `has_many :custom_attribute_definitions, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L83) | `has_many :custom_filters, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L84) | `has_many :dashboard_apps, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L85) | `has_many :data_imports, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L86) | `has_many :email_channels, dependent: :destroy_async, class_name: '::Channel::Email'` |
| [app/models/account.rb](../../../app/models/account.rb#L87) | `has_many :facebook_pages, dependent: :destroy_async, class_name: '::Channel::FacebookPage'` |
| [app/models/account.rb](../../../app/models/account.rb#L88) | `has_many :instagram_channels, dependent: :destroy_async, class_name: '::Channel::Instagram'` |
| [app/models/account.rb](../../../app/models/account.rb#L89) | `has_many :tiktok_channels, dependent: :destroy_async, class_name: '::Channel::Tiktok'` |
| [app/models/account.rb](../../../app/models/account.rb#L90) | `has_many :hooks, dependent: :destroy_async, class_name: 'Integrations::Hook'` |
| [app/models/account.rb](../../../app/models/account.rb#L91) | `has_many :inboxes, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L92) | `has_many :labels, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L93) | `has_many :line_channels, dependent: :destroy_async, class_name: '::Channel::Line'` |
| [app/models/account.rb](../../../app/models/account.rb#L94) | `has_many :mentions, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L95) | `has_many :messages, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L96) | `has_many :notes, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L97) | `has_many :notification_settings, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L98) | `has_many :notifications, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L99) | `has_many :portals, dependent: :destroy_async, class_name: '::Portal'` |
| [app/models/account.rb](../../../app/models/account.rb#L100) | `has_many :sms_channels, dependent: :destroy_async, class_name: '::Channel::Sms'` |
| [app/models/account.rb](../../../app/models/account.rb#L101) | `has_many :teams, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L102) | `has_many :telegram_channels, dependent: :destroy_async, class_name: '::Channel::Telegram'` |
| [app/models/account.rb](../../../app/models/account.rb#L103) | `has_many :twilio_sms, dependent: :destroy_async, class_name: '::Channel::TwilioSms'` |
| [app/models/account.rb](../../../app/models/account.rb#L104) | `has_many :twitter_profiles, dependent: :destroy_async, class_name: '::Channel::TwitterProfile'` |
| [app/models/account.rb](../../../app/models/account.rb#L105) | `has_many :users, through: :account_users` |
| [app/models/account.rb](../../../app/models/account.rb#L106) | `has_many :web_widgets, dependent: :destroy_async, class_name: '::Channel::WebWidget'` |
| [app/models/account.rb](../../../app/models/account.rb#L107) | `has_many :webhooks, dependent: :destroy_async` |
| [app/models/account.rb](../../../app/models/account.rb#L108) | `has_many :whatsapp_channels, dependent: :destroy_async, class_name: '::Channel::Whatsapp'` |
| [app/models/account.rb](../../../app/models/account.rb#L109) | `has_many :working_hours, dependent: :destroy_async` |
| [app/models/account_user.rb](../../../app/models/account_user.rb#L30) | `belongs_to :account` |
| [app/models/account_user.rb](../../../app/models/account_user.rb#L31) | `belongs_to :user` |
| [app/models/account_user.rb](../../../app/models/account_user.rb#L32) | `belongs_to :inviter, class_name: 'User', optional: true` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L32) | `has_many :agent_bot_inboxes, dependent: :destroy_async` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L33) | `has_many :inboxes, through: :agent_bot_inboxes` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L34) | `has_many :messages, as: :sender, dependent: :nullify` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L35) | `has_many :platform_app_permissibles, as: :permissible, dependent: :destroy` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L36) | `has_many :assigned_conversations, class_name: 'Conversation',` |
| [app/models/agent_bot.rb](../../../app/models/agent_bot.rb#L41) | `belongs_to :account, optional: true` |
| [app/models/agent_bot_inbox.rb](../../../app/models/agent_bot_inbox.rb#L19) | `belongs_to :inbox` |
| [app/models/agent_bot_inbox.rb](../../../app/models/agent_bot_inbox.rb#L20) | `belongs_to :agent_bot` |
| [app/models/agent_bot_inbox.rb](../../../app/models/agent_bot_inbox.rb#L21) | `belongs_to :account` |
| [app/models/ai_agent/integration.rb](../../../app/models/ai_agent/integration.rb#L23) | `belongs_to :account` |
| [app/models/ai_agent/integration.rb](../../../app/models/ai_agent/integration.rb#L24) | `belongs_to :ai_agent` |
| [app/models/ai_agent/knowledge_chunk.rb](../../../app/models/ai_agent/knowledge_chunk.rb#L25) | `belongs_to :account` |
| [app/models/ai_agent/knowledge_chunk.rb](../../../app/models/ai_agent/knowledge_chunk.rb#L26) | `belongs_to :ai_agent` |
| [app/models/ai_agent/knowledge_chunk.rb](../../../app/models/ai_agent/knowledge_chunk.rb#L27) | `belongs_to :chunkable, polymorphic: true` |
| [app/models/ai_agent/knowledge_source.rb](../../../app/models/ai_agent/knowledge_source.rb#L36) | `belongs_to :account` |
| [app/models/ai_agent/knowledge_source.rb](../../../app/models/ai_agent/knowledge_source.rb#L37) | `belongs_to :ai_agent` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L76) | `belongs_to :account` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L77) | `belongs_to :ai_agent` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L78) | `belongs_to :brand, class_name: 'AiAgent::ProductOption', optional: true` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L79) | `belongs_to :category, class_name: 'AiAgent::ProductOption', optional: true` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L80) | `belongs_to :price_unit, class_name: 'AiAgent::ProductOption', optional: true` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L85) | `belongs_to :parent, class_name: 'AiAgent::Product', optional: true, touch: true, inverse_of: :variants` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L86) | `has_many :variants, -> { order(:id) }, class_name: 'AiAgent::Product', foreign_key: :parent_id, inverse_of: :parent, dependent: :destroy,` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L88) | `has_many :promotion_products, class_name: 'AiAgent::PromotionProduct', dependent: :delete_all` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L89) | `has_many :promotions, through: :promotion_products` |
| [app/models/ai_agent/product.rb](../../../app/models/ai_agent/product.rb#L97) | `has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all` |
| [app/models/ai_agent/product_import.rb](../../../app/models/ai_agent/product_import.rb#L19) | `belongs_to :account` |
| [app/models/ai_agent/product_import.rb](../../../app/models/ai_agent/product_import.rb#L20) | `belongs_to :ai_agent` |
| [app/models/ai_agent/product_import.rb](../../../app/models/ai_agent/product_import.rb#L22) | `belongs_to :user, optional: true` |
| [app/models/ai_agent/product_option.rb](../../../app/models/ai_agent/product_option.rb#L25) | `belongs_to :account` |
| [app/models/ai_agent/product_option.rb](../../../app/models/ai_agent/product_option.rb#L26) | `belongs_to :ai_agent` |
| [app/models/ai_agent/product_option.rb](../../../app/models/ai_agent/product_option.rb#L30) | `has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all` |
| [app/models/ai_agent/promotion.rb](../../../app/models/ai_agent/promotion.rb#L29) | `belongs_to :account` |
| [app/models/ai_agent/promotion.rb](../../../app/models/ai_agent/promotion.rb#L30) | `belongs_to :ai_agent` |
| [app/models/ai_agent/promotion.rb](../../../app/models/ai_agent/promotion.rb#L31) | `has_many :promotion_products, class_name: 'AiAgent::PromotionProduct', dependent: :delete_all` |
| [app/models/ai_agent/promotion.rb](../../../app/models/ai_agent/promotion.rb#L32) | `has_many :products, through: :promotion_products` |
| [app/models/ai_agent/promotion_product.rb](../../../app/models/ai_agent/promotion_product.rb#L18) | `belongs_to :promotion, class_name: 'AiAgent::Promotion'` |
| [app/models/ai_agent/promotion_product.rb](../../../app/models/ai_agent/promotion_product.rb#L19) | `belongs_to :product, class_name: 'AiAgent::Product'` |
| [app/models/ai_agent/reply_trace.rb](../../../app/models/ai_agent/reply_trace.rb#L60) | `belongs_to :account` |
| [app/models/ai_agent/reply_trace.rb](../../../app/models/ai_agent/reply_trace.rb#L61) | `belongs_to :ai_agent` |
| [app/models/ai_agent/reply_trace.rb](../../../app/models/ai_agent/reply_trace.rb#L62) | `belongs_to :conversation` |
| [app/models/ai_agent/reply_trace.rb](../../../app/models/ai_agent/reply_trace.rb#L63) | `belongs_to :message` |
| [app/models/ai_agent/request_log.rb](../../../app/models/ai_agent/request_log.rb#L40) | `belongs_to :account` |
| [app/models/ai_agent/request_log.rb](../../../app/models/ai_agent/request_log.rb#L41) | `belongs_to :ai_agent` |
| [app/models/ai_agent/request_log.rb](../../../app/models/ai_agent/request_log.rb#L42) | `belongs_to :conversation, optional: true` |
| [app/models/ai_agent/request_log.rb](../../../app/models/ai_agent/request_log.rb#L43) | `belongs_to :message, optional: true` |
| [app/models/ai_agent/request_log.rb](../../../app/models/ai_agent/request_log.rb#L44) | `belongs_to :reply_trace, class_name: 'AiAgent::ReplyTrace', optional: true` |
| [app/models/ai_agent/takeover.rb](../../../app/models/ai_agent/takeover.rb#L28) | `belongs_to :account` |
| [app/models/ai_agent/takeover.rb](../../../app/models/ai_agent/takeover.rb#L29) | `belongs_to :inbox` |
| [app/models/ai_agent/takeover.rb](../../../app/models/ai_agent/takeover.rb#L30) | `belongs_to :conversation` |
| [app/models/ai_agent/takeover.rb](../../../app/models/ai_agent/takeover.rb#L32) | `belongs_to :user, optional: true` |
| [app/models/ai_agent/takeover.rb](../../../app/models/ai_agent/takeover.rb#L33) | `belongs_to :previous_assignee, class_name: 'User', optional: true` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L80) | `belongs_to :account` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L81) | `has_many :knowledge_sources, class_name: 'AiAgent::KnowledgeSource', dependent: :destroy` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L82) | `has_many :products, class_name: 'AiAgent::Product', dependent: :destroy` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L84) | `has_many :product_options, class_name: 'AiAgent::ProductOption', dependent: :destroy` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L85) | `has_many :product_imports, class_name: 'AiAgent::ProductImport', dependent: :delete_all` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L86) | `has_many :promotions, class_name: 'AiAgent::Promotion', dependent: :destroy` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L87) | `has_many :knowledge_chunks, class_name: 'AiAgent::KnowledgeChunk', dependent: :delete_all` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L88) | `has_many :reply_traces, class_name: 'AiAgent::ReplyTrace', dependent: :delete_all` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L89) | `has_many :request_logs, class_name: 'AiAgent::RequestLog', dependent: :delete_all` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L90) | `has_many :bookings, dependent: :nullify` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L91) | `has_many :ai_agent_inboxes, dependent: :destroy` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L92) | `has_one :google_sheets_integration, -> { where(integration_type: 'google_sheets') },` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L94) | `has_many :inboxes, through: :ai_agent_inboxes` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L95) | `has_many :messages, as: :sender, dependent: :nullify` |
| [app/models/ai_agent.rb](../../../app/models/ai_agent.rb#L96) | `has_many :assigned_conversations, class_name: 'Conversation',` |
| [app/models/ai_agent_inbox.rb](../../../app/models/ai_agent_inbox.rb#L25) | `belongs_to :ai_agent` |
| [app/models/ai_agent_inbox.rb](../../../app/models/ai_agent_inbox.rb#L26) | `belongs_to :inbox` |
| [app/models/article.rb](../../../app/models/article.rb#L40) | `has_many :associated_articles,` |
| [app/models/article.rb](../../../app/models/article.rb#L46) | `belongs_to :root_article,` |
| [app/models/article.rb](../../../app/models/article.rb#L51) | `belongs_to :account` |
| [app/models/article.rb](../../../app/models/article.rb#L52) | `belongs_to :category, optional: true` |
| [app/models/article.rb](../../../app/models/article.rb#L53) | `belongs_to :portal` |
| [app/models/article.rb](../../../app/models/article.rb#L54) | `belongs_to :author, class_name: 'User', inverse_of: :articles` |
| [app/models/assignment_policy.rb](../../../app/models/assignment_policy.rb#L27) | `belongs_to :account` |
| [app/models/assignment_policy.rb](../../../app/models/assignment_policy.rb#L28) | `has_many :inbox_assignment_policies, dependent: :destroy` |
| [app/models/assignment_policy.rb](../../../app/models/assignment_policy.rb#L29) | `has_many :inboxes, through: :inbox_assignment_policies` |
| [app/models/attachment.rb](../../../app/models/attachment.rb#L41) | `belongs_to :account` |
| [app/models/attachment.rb](../../../app/models/attachment.rb#L42) | `belongs_to :message` |
| [app/models/automation_rule.rb](../../../app/models/automation_rule.rb#L30) | `belongs_to :account` |
| [app/models/automation_rule.rb](../../../app/models/automation_rule.rb#L31) | `has_many :pending_executions, class_name: 'AutomationRulePendingExecution', dependent: :delete_all` |
| [app/models/automation_rule_pending_execution.rb](../../../app/models/automation_rule_pending_execution.rb#L34) | `belongs_to :automation_rule` |
| [app/models/automation_rule_pending_execution.rb](../../../app/models/automation_rule_pending_execution.rb#L35) | `belongs_to :conversation` |
| [app/models/automation_rule_pending_execution.rb](../../../app/models/automation_rule_pending_execution.rb#L36) | `belongs_to :account` |
| [app/models/automation_rule_pending_execution.rb](../../../app/models/automation_rule_pending_execution.rb#L37) | `belongs_to :message, optional: true` |
| [app/models/booking.rb](../../../app/models/booking.rb#L46) | `belongs_to :account` |
| [app/models/booking.rb](../../../app/models/booking.rb#L47) | `belongs_to :conversation` |
| [app/models/booking.rb](../../../app/models/booking.rb#L48) | `belongs_to :contact` |
| [app/models/booking.rb](../../../app/models/booking.rb#L49) | `belongs_to :ai_agent, optional: true` |
| [app/models/booking.rb](../../../app/models/booking.rb#L50) | `belongs_to :rescheduled_from, class_name: 'Booking', optional: true` |
| [app/models/booking.rb](../../../app/models/booking.rb#L51) | `belongs_to :reviewed_by, class_name: 'User', optional: true` |
| [app/models/booking.rb](../../../app/models/booking.rb#L75) | `has_many :audits, -> { order(version: :asc) }, as: :auditable, class_name: 'Audited::Audit', inverse_of: :auditable, dependent: :delete_all` |
| [app/models/campaign.rb](../../../app/models/campaign.rb#L47) | `belongs_to :account` |
| [app/models/campaign.rb](../../../app/models/campaign.rb#L48) | `belongs_to :inbox` |
| [app/models/campaign.rb](../../../app/models/campaign.rb#L49) | `belongs_to :sender, class_name: 'User', optional: true` |
| [app/models/campaign.rb](../../../app/models/campaign.rb#L55) | `has_many :conversations, dependent: :nullify, autosave: true` |
| [app/models/campaign.rb](../../../app/models/campaign.rb#L56) | `has_many :campaign_recipients, dependent: :delete_all` |
| [app/models/campaign_recipient.rb](../../../app/models/campaign_recipient.rb#L41) | `belongs_to :account` |
| [app/models/campaign_recipient.rb](../../../app/models/campaign_recipient.rb#L42) | `belongs_to :campaign` |
| [app/models/campaign_recipient.rb](../../../app/models/campaign_recipient.rb#L43) | `belongs_to :contact` |
| [app/models/campaign_recipient.rb](../../../app/models/campaign_recipient.rb#L44) | `belongs_to :inbox` |
| [app/models/canned_response.rb](../../../app/models/canned_response.rb#L21) | `belongs_to :account` |
| [app/models/category.rb](../../../app/models/category.rb#L29) | `belongs_to :account` |
| [app/models/category.rb](../../../app/models/category.rb#L30) | `belongs_to :portal` |
| [app/models/category.rb](../../../app/models/category.rb#L31) | `has_many :folders, dependent: :destroy_async` |
| [app/models/category.rb](../../../app/models/category.rb#L32) | `has_many :articles, dependent: :nullify` |
| [app/models/category.rb](../../../app/models/category.rb#L33) | `has_many :category_related_categories,` |
| [app/models/category.rb](../../../app/models/category.rb#L36) | `has_many :related_categories,` |
| [app/models/category.rb](../../../app/models/category.rb#L40) | `has_many :sub_categories,` |
| [app/models/category.rb](../../../app/models/category.rb#L45) | `has_many :associated_categories,` |
| [app/models/category.rb](../../../app/models/category.rb#L50) | `belongs_to :parent_category, class_name: :Category, optional: true` |
| [app/models/category.rb](../../../app/models/category.rb#L51) | `belongs_to :root_category,` |
| [app/models/channel/web_widget.rb](../../../app/models/channel/web_widget.rb#L45) | `has_many :portals, foreign_key: 'channel_web_widget_id', dependent: :nullify, inverse_of: :channel_web_widget` |
| [app/models/concerns/access_tokenable.rb](../../../app/models/concerns/access_tokenable.rb#L4) | `has_one :access_token, as: :owner, dependent: :destroy_async` |
| [app/models/concerns/channelable.rb](../../../app/models/concerns/channelable.rb#L5) | `belongs_to :account` |
| [app/models/concerns/channelable.rb](../../../app/models/concerns/channelable.rb#L6) | `has_one :inbox, as: :channel, dependent: :destroy_async, touch: true` |
| [app/models/concerns/out_of_offisable.rb](../../../app/models/concerns/out_of_offisable.rb#L18) | `has_many :working_hours, dependent: :destroy_async` |
| [app/models/concerns/reportable.rb](../../../app/models/concerns/reportable.rb#L7) | `has_many :reporting_events, dependent: :destroy` |
| [app/models/contact.rb](../../../app/models/contact.rb#L58) | `belongs_to :account` |
| [app/models/contact.rb](../../../app/models/contact.rb#L59) | `has_many :conversations, dependent: :destroy_async` |
| [app/models/contact.rb](../../../app/models/contact.rb#L60) | `has_many :contact_inboxes, dependent: :destroy_async` |
| [app/models/contact.rb](../../../app/models/contact.rb#L61) | `has_many :csat_survey_responses, dependent: :destroy_async` |
| [app/models/contact.rb](../../../app/models/contact.rb#L62) | `has_many :inboxes, through: :contact_inboxes` |
| [app/models/contact.rb](../../../app/models/contact.rb#L63) | `has_many :messages, as: :sender, dependent: :destroy_async` |
| [app/models/contact.rb](../../../app/models/contact.rb#L64) | `has_many :notes, dependent: :destroy_async` |
| [app/models/contact_inbox.rb](../../../app/models/contact_inbox.rb#L31) | `belongs_to :contact` |
| [app/models/contact_inbox.rb](../../../app/models/contact_inbox.rb#L32) | `belongs_to :inbox` |
| [app/models/contact_inbox.rb](../../../app/models/contact_inbox.rb#L34) | `has_many :conversations, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L114) | `belongs_to :account` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L115) | `belongs_to :inbox` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L116) | `belongs_to :assignee, class_name: 'User', optional: true, inverse_of: :assigned_conversations` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L117) | `belongs_to :ai_assignee,` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L122) | `belongs_to :contact` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L123) | `belongs_to :contact_inbox` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L124) | `belongs_to :team, optional: true` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L125) | `belongs_to :campaign, optional: true` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L127) | `has_many :mentions, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L128) | `has_many :messages, dependent: :destroy_async, autosave: true` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L129) | `has_one :csat_survey_response, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L130) | `has_many :conversation_participants, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L131) | `has_many :notifications, as: :primary_actor, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L132) | `has_many :attachments, through: :messages` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L133) | `has_many :reporting_events, dependent: :destroy_async` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L134) | `has_many :automation_rule_pending_executions, dependent: :delete_all` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L135) | `has_many :ai_agent_reply_traces, class_name: 'AiAgent::ReplyTrace', dependent: :delete_all` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L136) | `has_many :ai_agent_request_logs, class_name: 'AiAgent::RequestLog', dependent: :delete_all` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L137) | `has_many :ai_agent_takeovers, class_name: 'AiAgent::Takeover', dependent: :delete_all` |
| [app/models/conversation.rb](../../../app/models/conversation.rb#L139) | `has_many :bookings, dependent: :destroy` |
| [app/models/conversation_participant.rb](../../../app/models/conversation_participant.rb#L26) | `belongs_to :account` |
| [app/models/conversation_participant.rb](../../../app/models/conversation_participant.rb#L27) | `belongs_to :conversation` |
| [app/models/conversation_participant.rb](../../../app/models/conversation_participant.rb#L28) | `belongs_to :user` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L29) | `belongs_to :account` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L30) | `belongs_to :conversation` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L31) | `belongs_to :contact` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L32) | `belongs_to :message` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L33) | `belongs_to :assigned_agent, class_name: 'User', optional: true, inverse_of: :csat_survey_responses` |
| [app/models/csat_survey_response.rb](../../../app/models/csat_survey_response.rb#L34) | `belongs_to :review_notes_updated_by, class_name: 'User', optional: true` |
| [app/models/custom_attribute_definition.rb](../../../app/models/custom_attribute_definition.rb#L48) | `belongs_to :account` |
| [app/models/custom_filter.rb](../../../app/models/custom_filter.rb#L20) | `belongs_to :user` |
| [app/models/custom_filter.rb](../../../app/models/custom_filter.rb#L21) | `belongs_to :account` |
| [app/models/dashboard_app.rb](../../../app/models/dashboard_app.rb#L19) | `belongs_to :user` |
| [app/models/dashboard_app.rb](../../../app/models/dashboard_app.rb#L20) | `belongs_to :account` |
| [app/models/data_import.rb](../../../app/models/data_import.rb#L43) | `belongs_to :account` |
| [app/models/data_import.rb](../../../app/models/data_import.rb#L44) | `belongs_to :initiated_by, class_name: 'User', optional: true` |
| [app/models/data_import.rb](../../../app/models/data_import.rb#L48) | `has_many :items, class_name: 'DataImportItem', dependent: :destroy_async` |
| [app/models/data_import.rb](../../../app/models/data_import.rb#L49) | `has_many :mappings, class_name: 'DataImportMapping', dependent: :destroy_async` |
| [app/models/data_import.rb](../../../app/models/data_import.rb#L50) | `has_many :import_errors, class_name: 'DataImportError', dependent: :destroy_async` |
| [app/models/data_import_error.rb](../../../app/models/data_import_error.rb#L25) | `belongs_to :data_import` |
| [app/models/data_import_error.rb](../../../app/models/data_import_error.rb#L26) | `belongs_to :data_import_item, optional: true` |
| [app/models/data_import_item.rb](../../../app/models/data_import_item.rb#L28) | `belongs_to :data_import` |
| [app/models/data_import_item.rb](../../../app/models/data_import_item.rb#L29) | `has_many :import_errors, class_name: 'DataImportError', dependent: :destroy_async` |
| [app/models/data_import_mapping.rb](../../../app/models/data_import_mapping.rb#L24) | `belongs_to :data_import` |
| [app/models/data_import_mapping.rb](../../../app/models/data_import_mapping.rb#L25) | `belongs_to :account` |
| [app/models/email_template.rb](../../../app/models/email_template.rb#L30) | `belongs_to :account, optional: true` |
| [app/models/email_template.rb](../../../app/models/email_template.rb#L31) | `belongs_to :inbox, optional: true` |
| [app/models/folder.rb](../../../app/models/folder.rb#L13) | `belongs_to :account` |
| [app/models/folder.rb](../../../app/models/folder.rb#L14) | `belongs_to :category` |
| [app/models/folder.rb](../../../app/models/folder.rb#L15) | `has_many :articles, dependent: :nullify` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L59) | `belongs_to :account` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L60) | `belongs_to :portal, optional: true` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L62) | `belongs_to :channel, polymorphic: true, dependent: :destroy` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L64) | `has_many :campaigns, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L65) | `has_many :contact_inboxes, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L66) | `has_many :contacts, through: :contact_inboxes` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L68) | `has_many :inbox_members, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L69) | `has_many :members, through: :inbox_members, source: :user` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L70) | `has_many :conversations, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L71) | `has_many :messages, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L72) | `has_many :email_templates, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L74) | `has_one :inbox_assignment_policy, dependent: :destroy` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L75) | `has_one :assignment_policy, through: :inbox_assignment_policy` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L76) | `has_one :agent_bot_inbox, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L77) | `has_one :agent_bot, through: :agent_bot_inbox` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L78) | `has_one :ai_agent_inbox, dependent: :destroy` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L79) | `has_one :ai_agent, through: :ai_agent_inbox` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L80) | `has_many :webhooks, dependent: :destroy_async` |
| [app/models/inbox.rb](../../../app/models/inbox.rb#L81) | `has_many :hooks, dependent: :destroy_async, class_name: 'Integrations::Hook'` |
| [app/models/inbox_assignment_policy.rb](../../../app/models/inbox_assignment_policy.rb#L17) | `belongs_to :inbox` |
| [app/models/inbox_assignment_policy.rb](../../../app/models/inbox_assignment_policy.rb#L18) | `belongs_to :assignment_policy` |
| [app/models/inbox_member.rb](../../../app/models/inbox_member.rb#L22) | `belongs_to :user` |
| [app/models/inbox_member.rb](../../../app/models/inbox_member.rb#L23) | `belongs_to :inbox` |
| [app/models/integrations/hook.rb](../../../app/models/integrations/hook.rb#L45) | `belongs_to :account` |
| [app/models/integrations/hook.rb](../../../app/models/integrations/hook.rb#L46) | `belongs_to :inbox, optional: true` |
| [app/models/label.rb](../../../app/models/label.rb#L23) | `belongs_to :account` |
| [app/models/macro.rb](../../../app/models/macro.rb#L22) | `belongs_to :account` |
| [app/models/macro.rb](../../../app/models/macro.rb#L23) | `belongs_to :created_by,` |
| [app/models/macro.rb](../../../app/models/macro.rb#L25) | `belongs_to :updated_by,` |
| [app/models/mention.rb](../../../app/models/mention.rb#L30) | `belongs_to :account` |
| [app/models/mention.rb](../../../app/models/mention.rb#L31) | `belongs_to :conversation` |
| [app/models/mention.rb](../../../app/models/mention.rb#L32) | `belongs_to :user` |
| [app/models/message.rb](../../../app/models/message.rb#L129) | `belongs_to :account` |
| [app/models/message.rb](../../../app/models/message.rb#L130) | `belongs_to :inbox` |
| [app/models/message.rb](../../../app/models/message.rb#L131) | `belongs_to :conversation` |
| [app/models/message.rb](../../../app/models/message.rb#L132) | `belongs_to :sender, polymorphic: true, optional: true` |
| [app/models/message.rb](../../../app/models/message.rb#L134) | `has_many :attachments, dependent: :destroy, autosave: true, before_add: :validate_attachments_limit` |
| [app/models/message.rb](../../../app/models/message.rb#L135) | `has_one :csat_survey_response, dependent: :destroy_async` |
| [app/models/message.rb](../../../app/models/message.rb#L136) | `has_many :notifications, as: :primary_actor, dependent: :destroy_async` |
| [app/models/note.rb](../../../app/models/note.rb#L25) | `belongs_to :account` |
| [app/models/note.rb](../../../app/models/note.rb#L26) | `belongs_to :contact` |
| [app/models/note.rb](../../../app/models/note.rb#L27) | `belongs_to :user, optional: true` |
| [app/models/notification.rb](../../../app/models/notification.rb#L32) | `belongs_to :account` |
| [app/models/notification.rb](../../../app/models/notification.rb#L33) | `belongs_to :user` |
| [app/models/notification.rb](../../../app/models/notification.rb#L35) | `belongs_to :primary_actor, polymorphic: true` |
| [app/models/notification.rb](../../../app/models/notification.rb#L36) | `belongs_to :secondary_actor, polymorphic: true, optional: true` |
| [app/models/notification_setting.rb](../../../app/models/notification_setting.rb#L22) | `belongs_to :account` |
| [app/models/notification_setting.rb](../../../app/models/notification_setting.rb#L23) | `belongs_to :user` |
| [app/models/notification_subscription.rb](../../../app/models/notification_subscription.rb#L20) | `belongs_to :user` |
| [app/models/platform_app.rb](../../../app/models/platform_app.rb#L15) | `has_many :platform_app_permissibles, dependent: :destroy_async` |
| [app/models/platform_app_permissible.rb](../../../app/models/platform_app_permissible.rb#L22) | `belongs_to :platform_app` |
| [app/models/platform_app_permissible.rb](../../../app/models/platform_app_permissible.rb#L23) | `belongs_to :permissible, polymorphic: true` |
| [app/models/portal.rb](../../../app/models/portal.rb#L33) | `belongs_to :account` |
| [app/models/portal.rb](../../../app/models/portal.rb#L34) | `has_many :categories, dependent: :destroy_async` |
| [app/models/portal.rb](../../../app/models/portal.rb#L35) | `has_many :folders,  through: :categories` |
| [app/models/portal.rb](../../../app/models/portal.rb#L36) | `has_many :articles, dependent: :destroy_async` |
| [app/models/portal.rb](../../../app/models/portal.rb#L38) | `has_many :inboxes, dependent: :nullify` |
| [app/models/portal.rb](../../../app/models/portal.rb#L39) | `belongs_to :channel_web_widget, class_name: 'Channel::WebWidget', optional: true` |
| [app/models/related_category.rb](../../../app/models/related_category.rb#L17) | `belongs_to :related_category, class_name: 'Category'` |
| [app/models/related_category.rb](../../../app/models/related_category.rb#L18) | `belongs_to :category, class_name: 'Category'` |
| [app/models/reporting_event.rb](../../../app/models/reporting_event.rb#L35) | `belongs_to :account` |
| [app/models/reporting_event.rb](../../../app/models/reporting_event.rb#L36) | `belongs_to :user, optional: true` |
| [app/models/reporting_event.rb](../../../app/models/reporting_event.rb#L37) | `belongs_to :inbox, optional: true` |
| [app/models/reporting_event.rb](../../../app/models/reporting_event.rb#L38) | `belongs_to :conversation, optional: true` |
| [app/models/reporting_events_rollup.rb](../../../app/models/reporting_events_rollup.rb#L25) | `belongs_to :account` |
| [app/models/team.rb](../../../app/models/team.rb#L23) | `belongs_to :account` |
| [app/models/team.rb](../../../app/models/team.rb#L24) | `has_many :team_members, dependent: :destroy_async` |
| [app/models/team.rb](../../../app/models/team.rb#L25) | `has_many :members, through: :team_members, source: :user` |
| [app/models/team.rb](../../../app/models/team.rb#L26) | `has_many :conversations, dependent: :nullify` |
| [app/models/team_member.rb](../../../app/models/team_member.rb#L18) | `belongs_to :user` |
| [app/models/team_member.rb](../../../app/models/team_member.rb#L19) | `belongs_to :team` |
| [app/models/user.rb](../../../app/models/user.rb#L87) | `has_many :account_users, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L88) | `has_many :accounts, through: :account_users` |
| [app/models/user.rb](../../../app/models/user.rb#L91) | `has_many :assigned_conversations, foreign_key: 'assignee_id', class_name: 'Conversation', dependent: :nullify, inverse_of: :assignee` |
| [app/models/user.rb](../../../app/models/user.rb#L93) | `has_many :csat_survey_responses, foreign_key: 'assigned_agent_id', dependent: :nullify, inverse_of: :assigned_agent` |
| [app/models/user.rb](../../../app/models/user.rb#L94) | `has_many :reviewed_csat_survey_responses, foreign_key: 'review_notes_updated_by_id', class_name: 'CsatSurveyResponse',` |
| [app/models/user.rb](../../../app/models/user.rb#L96) | `has_many :conversation_participants, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L97) | `has_many :participating_conversations, through: :conversation_participants, source: :conversation` |
| [app/models/user.rb](../../../app/models/user.rb#L99) | `has_many :inbox_members, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L100) | `has_many :inboxes, through: :inbox_members, source: :inbox` |
| [app/models/user.rb](../../../app/models/user.rb#L101) | `has_many :messages, as: :sender, dependent: :nullify` |
| [app/models/user.rb](../../../app/models/user.rb#L102) | `has_many :invitees, through: :account_users, class_name: 'User', foreign_key: 'inviter_id', source: :inviter, dependent: :nullify` |
| [app/models/user.rb](../../../app/models/user.rb#L104) | `has_many :user_sessions, dependent: :destroy` |
| [app/models/user.rb](../../../app/models/user.rb#L105) | `has_many :custom_filters, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L106) | `has_many :dashboard_apps, dependent: :nullify` |
| [app/models/user.rb](../../../app/models/user.rb#L107) | `has_many :mentions, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L108) | `has_many :notes, dependent: :nullify` |
| [app/models/user.rb](../../../app/models/user.rb#L109) | `has_many :notification_settings, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L110) | `has_many :notification_subscriptions, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L111) | `has_many :notifications, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L112) | `has_many :team_members, dependent: :destroy_async` |
| [app/models/user.rb](../../../app/models/user.rb#L113) | `has_many :teams, through: :team_members` |
| [app/models/user.rb](../../../app/models/user.rb#L114) | `has_many :articles, foreign_key: 'author_id', dependent: :nullify, inverse_of: :author` |
| [app/models/user.rb](../../../app/models/user.rb#L117) | `has_many :macros, foreign_key: 'created_by_id', inverse_of: :created_by` |
| [app/models/user_session.rb](../../../app/models/user_session.rb#L35) | `belongs_to :user` |
| [app/models/webhook.rb](../../../app/models/webhook.rb#L22) | `belongs_to :account` |
| [app/models/webhook.rb](../../../app/models/webhook.rb#L23) | `belongs_to :inbox, optional: true` |
| [app/models/working_hour.rb](../../../app/models/working_hour.rb#L24) | `belongs_to :inbox` |

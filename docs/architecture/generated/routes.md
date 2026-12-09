# Route declarations

Static Rails route DSL inventory; nesting is preserved. This is not expanded `rails routes` output. Resolve concerns, mounts and constraints in source.

```ruby
   1: Rails.application.routes.draw do
   3:   mount_devise_token_auth_for 'User', at: 'auth', controllers: {
   4:     confirmations: 'devise_overrides/confirmations',
   5:     passwords: 'devise_overrides/passwords',
   6:     sessions: 'devise_overrides/sessions',
   7:     token_validations: 'devise_overrides/token_validations',
   8:     omniauth_callbacks: 'devise_overrides/omniauth_callbacks'
   9:   }, via: [:get, :post]
  11:   post 'resend_confirmation', to: 'auth/resend_confirmations#create'
  14:   if ActiveModel::Type::Boolean.new.cast(ENV.fetch('CW_API_ONLY_SERVER', false))
  15:     root to: 'api#index'
  16:   else
  17:     root to: 'dashboard#index'
  19:     get '/app', to: 'dashboard#index'
  20:     get '/app/*params', to: 'dashboard#index'
  21:     get '/app/accounts/:account_id/settings/inboxes/new/twitter', to: 'dashboard#index', as: 'app_new_twitter_inbox'
  22:     get '/app/accounts/:account_id/settings/inboxes/new/microsoft', to: 'dashboard#index', as: 'app_new_microsoft_inbox'
  23:     get '/app/accounts/:account_id/settings/inboxes/new/instagram', to: 'dashboard#index', as: 'app_new_instagram_inbox'
  24:     get '/app/accounts/:account_id/settings/inboxes/new/tiktok', to: 'dashboard#index', as: 'app_new_tiktok_inbox'
  25:     get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_twitter_inbox_agents'
  26:     get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_email_inbox_agents'
  27:     get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_instagram_inbox_agents'
  28:     get '/app/accounts/:account_id/settings/inboxes/new/:inbox_id/agents', to: 'dashboard#index', as: 'app_tiktok_inbox_agents'
  29:     get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_instagram_inbox_settings'
  30:     get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_tiktok_inbox_settings'
  31:     get '/app/accounts/:account_id/settings/inboxes/:inbox_id', to: 'dashboard#index', as: 'app_email_inbox_settings'
  32:     get '/app/accounts/:account_id/onboarding/inbox-setup', to: 'dashboard#index', as: 'app_onboarding_inbox_setup'
  34:     resource :widget, only: [:show]
  35:     namespace :survey do
  36:       resources :responses, only: [:show]
  37:     end
  38:     resource :slack_uploads, only: [:show]
  39:   end
  41:   get '/health', to: 'health#show'
  42:   get '/robots.txt', to: 'robots#show', format: false
  43:   get '/api', to: 'api#index'
  44:   namespace :api, defaults: { format: 'json' } do
  45:     namespace :v1 do
  48:       resources :accounts, only: [:create, :show, :update] do
  49:         member do
  50:           post :update_active_at
  51:           get :cache_keys
  52:         end
  54:         scope module: :accounts do
  55:           namespace :actions do
  56:             resource :contact_merge, only: [:create]
  57:           end
  58:           resource :bulk_actions, only: [:create]
  59:           resource :onboarding, only: [:update] do
  60:             get :help_center_generation
  61:           end
  62:           resources :agents, only: [:index, :create, :update, :destroy] do
  63:             post :bulk_create, on: :collection
  64:           end
  65:           namespace :captain do
  66:             resource :preferences, only: [:show, :update]
  67:             resource :tasks, only: [], controller: 'tasks' do
  68:               post :rewrite
  69:               post :summarize
  70:               post :reply_suggestion
  71:               post :label_suggestion
  72:               post :follow_up
  73:             end
  74:           end
  75:           resources :bookings, only: [:index, :create, :update] do
  76:             get :fields, on: :collection
  77:             member do
  78:               get :history
  79:               post :review
  80:             end
  81:           end
  82:           resources :ai_agents, only: [:index, :create, :show, :update, :destroy] do
  83:             get :models, on: :collection
  84:             member do
  85:               post :duplicate
  86:               post :train
  87:               post :playground
  88:               post :retrieval_test
  89:             end
  90:             scope module: :ai_agents do
  91:               resources :knowledge_sources, only: [:index, :create, :update, :destroy] do
  92:                 collection do
  93:                   get :stats
  94:                   post :collect_links
  95:                   post :websites
  96:                   post :bulk_destroy
  97:                 end
  98:                 member do
  99:                   post :resync
 100:                   get :chunks
 101:                 end
 102:               end
 103:               resources :products, only: [:index, :create, :update] do
 104:                 post :bulk_archive, on: :collection
 105:                 member do
 106:                   post :variants, action: :create_variant
 107:                   post :archive
 108:                   post :restore
 109:                   get :history
 110:                 end
 111:               end
 112:               resources :product_options, only: [:index, :create, :update, :destroy]
 113:               resources :promotions, only: [:index, :create, :update, :destroy] do
 114:                 post :bulk_destroy, on: :collection
 115:               end
 116:               resources :inboxes, only: [:update] do
 117:                 get :open_conversations, on: :member
 118:               end
 119:               resource :google_sheets, only: [:show, :update, :destroy] do
 120:                 post :authorization
 121:                 post :test_connection
 122:               end
 123:             end
 124:           end
 125:           resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 126:             delete :avatar, on: :member
 127:             post :reset_access_token, on: :member
 128:             post :reset_secret, on: :member
 129:           end
 130:           resources :contact_inboxes, only: [] do
 131:             collection do
 132:               post :filter
 133:             end
 134:           end
 135:           resources :assignable_agents, only: [:index]
 136:           resources :callbacks, only: [] do
 137:             collection do
 138:               post :register_facebook_page
 139:               get :register_facebook_page
 140:               post :facebook_pages
 141:               post :reauthorize_page
 142:             end
 143:           end
 144:           resources :canned_responses, only: [:index, :create, :update, :destroy]
 145:           resources :automation_rules, only: [:index, :create, :show, :update, :destroy] do
 146:             post :clone
 147:           end
 148:           resources :macros, only: [:index, :create, :show, :update, :destroy] do
 149:             post :execute, on: :member
 150:           end
 151:           resources :campaigns, only: [:index, :create, :show, :update, :destroy] do
 152:             scope module: :campaigns do
 153:               get 'analytics/metrics', to: 'analytics#metrics'
 154:               get 'analytics/contacts', to: 'analytics#contacts'
 155:             end
 156:           end
 157:           resources :dashboard_apps, only: [:index, :show, :create, :update, :destroy]
 158:           namespace :channels do
 159:             resource :twilio_channel, only: [:create]
 160:           end
 161:           resources :conversations, only: [:index, :create, :show, :update, :destroy] do
 162:             collection do
 163:               get :meta
 164:               get :search
 165:               get :unread_counts, to: 'conversations/unread_counts#index'
 166:               post :filter
 167:             end
 168:             scope module: :conversations do
 169:               resources :messages, only: [:index, :create, :destroy, :update] do
 170:                 member do
 171:                   post :translate
 172:                   post :retry
 173:                 end
 174:               end
 175:               resource :contact_info_request, only: [:create]
 176:               resources :assignments, only: [:create]
 177:               resources :labels, only: [:create, :index]
 178:               resource :participants, only: [:show, :create, :update, :destroy]
 179:               resource :direct_uploads, only: [:create]
 180:               resource :draft_messages, only: [:show, :update, :destroy]
 181:             end
 182:             member do
 183:               post :mute
 184:               post :unmute
 185:               post :transcript
 186:               post :toggle_status
 187:               post :toggle_priority
 188:               post :toggle_typing_status
 189:               post :update_last_seen
 190:               post :unread
 191:               post :custom_attributes
 192:               post :destroy_custom_attributes
 193:               get :attachments
 194:               get :inbox_assistant
 195:             end
 196:           end
 198:           resources :search, only: [:index] do
 199:             collection do
 200:               get :conversations
 201:               get :messages
 202:               get :contacts
 203:               get :articles
 204:             end
 205:           end
 207:           resources :contacts, only: [:index, :show, :update, :create, :destroy] do
 208:             collection do
 209:               get :active
 210:               get :search
 211:               post :filter
 212:               post :import
 213:               post :export
 214:             end
 215:             member do
 216:               get :contactable_inboxes
 217:               post :destroy_custom_attributes
 218:               delete :avatar
 219:             end
 220:             scope module: :contacts do
 221:               resources :conversations, only: [:index]
 222:               resources :contact_inboxes, only: [:create]
 223:               resources :labels, only: [:create, :index]
 224:               resources :notes
 225:               get :attachments, to: 'attachments#index'
 226:             end
 227:           end
 228:           resources :data_imports, only: [:index, :show, :create] do
 229:             collection do
 230:               post :validate_source
 231:             end
 232:             member do
 233:               post :start
 234:               post :retry, action: :retry_import
 235:               post :abandon
 236:               get :error_logs
 237:               get :skip_logs
 238:             end
 239:           end
 240:           resources :csat_survey_responses, only: [:index] do
 241:             collection do
 242:               get :metrics
 243:               get :download
 244:             end
 245:           end
 246:           resources :custom_attribute_definitions, only: [:index, :show, :create, :update, :destroy]
 247:           resources :custom_filters, only: [:index, :show, :create, :update, :destroy]
 248:           resource :branded_email_layout, only: [:show, :update]
 249:           resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
 250:             get :assignable_agents, on: :member
 251:             get :campaigns, on: :member
 252:             get :agent_bot, on: :member
 253:             get :message_templates, on: :member
 254:             post :set_agent_bot, on: :member
 255:             delete :avatar, on: :member
 256:             post :sync_templates, on: :member
 257:             put :whatsapp_business_management_token, on: :member
 258:             get :health, on: :member
 259:             post :register_webhook, on: :member
 260:             post :reset_secret, on: :member
 261:             post :rotate_hmac_token, on: :member
 263:             resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
 264:               post :analyze, on: :collection
 265:             end
 266:           end
 268:           resources :inbox_members, only: [:create, :show], param: :inbox_id do
 269:             collection do
 270:               delete :destroy
 271:               patch :update
 272:             end
 273:           end
 274:           resources :labels, only: [:index, :show, :create, :update, :destroy]
 276:           resources :notifications, only: [:index, :update, :destroy] do
 277:             collection do
 278:               post :read_all
 279:               get :unread_count
 280:               post :destroy_all
 281:             end
 282:             member do
 283:               post :snooze
 284:               post :unread
 285:             end
 286:           end
 287:           resource :notification_settings, only: [:show, :update]
 289:           resources :teams do
 290:             resources :team_members, only: [:index, :create] do
 291:               collection do
 292:                 delete :destroy
 293:                 patch :update
 294:               end
 295:             end
 296:           end
 299:           resources :assignment_policies do
 300:             resources :inboxes, only: [:index, :create, :destroy], module: :assignment_policies
 301:           end
 303:           resources :inboxes, only: [] do
 304:             resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
 305:           end
 307:           namespace :twitter do
 308:             resource :authorization, only: [:create]
 309:           end
 311:           namespace :microsoft do
 312:             resource :authorization, only: [:create]
 313:           end
 315:           namespace :google do
 316:             resource :authorization, only: [:create]
 317:           end
 319:           namespace :instagram do
 320:             resource :authorization, only: [:create]
 321:           end
 323:           namespace :tiktok do
 324:             resource :authorization, only: [:create]
 325:           end
 327:           namespace :notion do
 328:             resource :authorization, only: [:create]
 329:           end
 331:           namespace :whatsapp do
 332:             resource :authorization, only: [:create]
 333:             post 'manual/preview', to: 'manual_setup#preview'
 334:             post 'manual/connect', to: 'manual_setup#connect'
 335:             get 'manual/:inbox_id/webhook_status', to: 'manual_setup#webhook_status'
 336:             post 'manual/:inbox_id/setup_webhook', to: 'manual_setup#setup_webhook'
 337:           end
 339:           resources :webhooks, only: [:index, :create, :update, :destroy]
 340:           namespace :integrations do
 341:             resources :apps, only: [:index, :show]
 342:             resources :hooks, only: [:show, :create, :update, :destroy] do
 343:               member do
 344:                 post :process_event
 345:               end
 346:             end
 347:             resource :slack, only: [:create, :update, :destroy], controller: 'slack' do
 348:               member do
 349:                 get :list_all_channels
 350:               end
 351:             end
 352:             resource :dyte, controller: 'dyte', only: [] do
 353:               collection do
 354:                 post :create_a_meeting
 355:                 post :add_participant_to_meeting
 356:               end
 357:             end
 358:             resource :shopify, controller: 'shopify', only: [:destroy] do
 359:               collection do
 360:                 post :auth
 361:                 get :orders
 362:               end
 363:             end
 364:             resource :linear, controller: 'linear', only: [] do
 365:               collection do
 366:                 delete :destroy
 367:                 get :teams
 368:                 get :team_entities
 369:                 post :create_issue
 370:                 post :link_issue
 371:                 post :unlink_issue
 372:                 get :search_issue
 373:                 get :linked_issues
 374:               end
 375:             end
 376:             resource :notion, controller: 'notion', only: [] do
 377:               collection do
 378:                 delete :destroy
 379:               end
 380:             end
 381:           end
 382:           resources :portals do
 383:             member do
 384:               patch :archive
 385:               delete :logo
 386:               post :send_instructions
 387:               get :ssl_status
 388:             end
 389:             resources :categories do
 390:               post :reorder, on: :collection
 391:             end
 392:             namespace :articles do
 393:               resource :bulk_actions, only: [] do
 394:                 post :translate
 395:                 patch :update_status
 396:                 patch :update_category
 397:                 delete :delete_articles
 398:               end
 399:             end
 400:             resources :articles do
 401:               post :reorder, on: :collection
 402:             end
 403:           end
 405:           resources :upload, only: [:create]
 406:         end
 407:       end
 411:       namespace :integrations do
 412:         resources :webhooks, only: [:create]
 413:       end
 415:       resource :profile, only: [:show, :update] do
 416:         delete :avatar, on: :collection
 417:         member do
 418:           post :availability
 419:           post :auto_offline
 420:           put :set_active_account
 421:           post :resend_confirmation
 422:           post :reset_access_token
 423:         end
 426:         scope module: 'profile' do
 427:           resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
 428:             post :verify
 429:             post :backup_codes
 430:           end
 431:           resources :sessions, only: [:index, :destroy]
 432:         end
 433:       end
 435:       resource :notification_subscriptions, only: [:create, :destroy]
 437:       namespace :widget do
 438:         resource :direct_uploads, only: [:create]
 439:         resource :config, only: [:create]
 440:         resources :campaigns, only: [:index]
 441:         resources :events, only: [:create]
 442:         resources :messages, only: [:index, :create, :update]
 443:         resources :conversations, only: [:index, :create] do
 444:           collection do
 445:             post :destroy_custom_attributes
 446:             post :set_custom_attributes
 447:             post :update_last_seen
 448:             post :toggle_typing
 449:             post :transcript
 450:             get  :toggle_status
 451:           end
 452:         end
 453:         resource :contact, only: [:show, :update] do
 454:           collection do
 455:             post :destroy_custom_attributes
 456:             patch :set_user
 457:           end
 458:         end
 459:         resources :inbox_members, only: [:index]
 460:         resources :labels, only: [:create, :destroy]
 461:         namespace :integrations do
 462:           resource :dyte, controller: 'dyte', only: [] do
 463:             collection do
 464:               post :add_participant_to_meeting
 465:             end
 466:           end
 467:         end
 468:       end
 469:     end
 471:     namespace :v2 do
 472:       resources :accounts, only: [:create] do
 473:         scope module: :accounts do
 474:           resources :summary_reports, only: [] do
 475:             collection do
 476:               get :agent
 477:               get :team
 478:               get :inbox
 479:               get :label
 480:               get :channel
 481:             end
 482:           end
 483:           resources :reports, only: [:index] do
 484:             collection do
 485:               get :summary
 486:               get :bot_summary
 487:               get :agents
 488:               get :inboxes
 489:               get :labels
 490:               get :teams
 491:               get :conversations
 492:               get :conversations_summary
 493:               get :conversation_traffic
 494:               get :drilldown
 495:               get :bot_metrics
 496:               get :inbox_label_matrix
 497:               get :first_response_time_distribution
 498:               get :outgoing_messages_count
 499:             end
 500:           end
 501:           resource :year_in_review, only: [:show]
 502:           resources :live_reports, only: [] do
 503:             collection do
 504:               get :conversation_metrics
 505:               get :grouped_conversation_metrics
 506:             end
 507:           end
 508:         end
 509:       end
 510:     end
 511:   end
 515:   namespace :platform, defaults: { format: 'json' } do
 516:     namespace :api do
 517:       namespace :v1 do
 518:         resources :users, only: [:create, :show, :update, :destroy] do
 519:           member do
 520:             get :login
 521:             post :token
 522:           end
 523:         end
 524:         resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 525:           delete :avatar, on: :member
 526:         end
 527:         resources :accounts, only: [:index, :create, :show, :update, :destroy] do
 528:           resources :account_users, only: [:index, :create] do
 529:             collection do
 530:               delete :destroy
 531:             end
 532:           end
 533:           resources :email_channel_migrations, only: [:create]
 534:         end
 535:       end
 536:     end
 537:   end
 541:   namespace :public, defaults: { format: 'json' } do
 542:     namespace :api do
 543:       namespace :v1 do
 544:         resources :inboxes do
 545:           scope module: :inboxes do
 546:             resources :contacts, only: [:create, :show, :update] do
 547:               resources :conversations, only: [:index, :create, :show] do
 548:                 member do
 549:                   post :toggle_status
 550:                   post :toggle_typing
 551:                   post :update_last_seen
 552:                 end
 554:                 resources :messages, only: [:index, :create, :update]
 555:               end
 556:             end
 557:           end
 558:         end
 560:         resources :csat_survey, only: [:show, :update]
 561:       end
 562:     end
 563:   end
 565:   get 'hc/:slug', to: 'public/api/v1/portals#show'
 566:   get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
 567:   get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
 568:   get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
 569:   get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index'
 570:   get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
 571:   get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
 572:   get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
 573:   get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
 574:   get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
 575:                                             defaults: { format: :md }
 576:   get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article
 580:   scope path: 'app', as: 'app' do
 581:     resources :accounts, only: [:show] do
 582:       resources :conversations, only: [:show]
 583:     end
 584:   end
 588:   mount Facebook::Messenger::Server, at: 'bot'
 589:   get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
 590:   post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
 591:   post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
 592:   post 'webhooks/telegram', to: 'webhooks/telegram#process_payload'
 594:   post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
 595:   post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
 596:   get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
 597:   post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
 598:   get 'webhooks/instagram', to: 'webhooks/instagram#verify'
 599:   post 'webhooks/instagram', to: 'webhooks/instagram#events'
 600:   post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
 601:   post 'webhooks/shopify', to: 'webhooks/shopify#events'
 603:   namespace :twitter do
 604:     resource :callback, only: [:show]
 605:   end
 607:   namespace :linear do
 608:     resource :callback, only: [:show]
 609:   end
 611:   namespace :shopify do
 612:     resource :callback, only: [:show]
 613:   end
 615:   namespace :twilio do
 616:     resources :callback, only: [:create]
 617:     resources :delivery_status, only: [:create]
 618:   end
 620:   get 'microsoft/callback', to: 'microsoft/callbacks#show'
 621:   get 'google/callback', to: 'google/callbacks#show'
 622:   get 'ai_agents/google_sheets/callback', to: 'ai_agents/google_sheets_callbacks#show'
 623:   get 'instagram/callback', to: 'instagram/callbacks#show'
 624:   get 'tiktok/callback', to: 'tiktok/callbacks#show'
 625:   get 'notion/callback', to: 'notion/callbacks#show'
 628:   get '.well-known/assetlinks.json' => 'android_app#assetlinks'
 629:   get '.well-known/apple-app-site-association' => 'apple_app#site_association'
 630:   get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
 634:   require 'sidekiq/web'
 635:   require 'sidekiq/cron/web'
 637:   devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' }
 638:   devise_scope :super_admin do
 639:     get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
 640:     namespace :super_admin do
 641:       root to: 'dashboard#index'
 643:       resource :app_config, only: [:show, :create]
 644:       resource :push_diagnostics, only: [:show, :create] do
 645:         post :destroy_subscriptions, on: :collection
 646:       end
 649:       resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 650:         post :seed, on: :member
 651:         post :reset_cache, on: :member
 652:       end
 653:       resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 654:         delete :avatar, on: :member, action: :destroy_avatar
 655:         post :resend_confirmation, on: :member
 656:       end
 658:       resources :access_tokens, only: [:index, :show]
 659:       resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
 660:       resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 661:         delete :avatar, on: :member, action: :destroy_avatar
 662:       end
 663:       resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
 664:       resources :platform_banners
 665:       resource :instance_status, only: [:show]
 666:       resources :ai_request_logs, only: [:index, :show]
 668:       resources :account_features, only: [:update], param: :name
 669:       resource :settings, only: [:show] do
 670:         get :refresh, on: :collection
 671:       end
 674:       resources :account_users, only: [:new, :create, :show, :destroy]
 675:     end
 676:     authenticated :super_admin do
 677:       mount Sidekiq::Web => '/monitoring/sidekiq'
 678:     end
 679:   end
 681:   namespace :installation do
 682:     get 'onboarding', to: 'onboarding#index'
 683:     post 'onboarding', to: 'onboarding#create'
 684:   end
 688:   get '/swagger/*path', to: 'swagger#respond'
 689:   get '/swagger', to: 'swagger#respond'
 693:   resources :widget_tests, only: [:index] unless Rails.env.production?
 694: end
```

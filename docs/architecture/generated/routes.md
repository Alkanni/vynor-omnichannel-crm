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
 104:                 collection do
 105:                   post :bulk_archive
 106:                   get :template, to: 'product_imports#template'
 107:                   get :export
 108:                 end
 109:                 member do
 110:                   post :variants, action: :create_variant
 111:                   post :archive
 112:                   post :restore
 113:                   post :convert
 114:                   post :move
 115:                   get :history
 116:                 end
 117:               end
 118:               resources :product_options, only: [:index, :create, :update, :destroy]
 119:               resources :product_imports, only: [:index, :create, :show, :destroy] do
 120:                 post :confirm, on: :member
 121:               end
 122:               resources :promotions, only: [:index, :create, :update, :destroy] do
 123:                 post :bulk_destroy, on: :collection
 124:               end
 125:               resources :inboxes, only: [:update] do
 126:                 get :open_conversations, on: :member
 127:               end
 128:               resource :google_sheets, only: [:show, :update, :destroy] do
 129:                 post :authorization
 130:                 post :test_connection
 131:               end
 132:             end
 133:           end
 134:           resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 135:             delete :avatar, on: :member
 136:             post :reset_access_token, on: :member
 137:             post :reset_secret, on: :member
 138:           end
 139:           resources :contact_inboxes, only: [] do
 140:             collection do
 141:               post :filter
 142:             end
 143:           end
 144:           resources :assignable_agents, only: [:index]
 145:           resources :callbacks, only: [] do
 146:             collection do
 147:               post :register_facebook_page
 148:               get :register_facebook_page
 149:               post :facebook_pages
 150:               post :reauthorize_page
 151:             end
 152:           end
 153:           resources :canned_responses, only: [:index, :create, :update, :destroy]
 154:           resources :automation_rules, only: [:index, :create, :show, :update, :destroy] do
 155:             post :clone
 156:           end
 157:           resources :macros, only: [:index, :create, :show, :update, :destroy] do
 158:             post :execute, on: :member
 159:           end
 160:           resources :campaigns, only: [:index, :create, :show, :update, :destroy] do
 161:             scope module: :campaigns do
 162:               get 'analytics/metrics', to: 'analytics#metrics'
 163:               get 'analytics/contacts', to: 'analytics#contacts'
 164:             end
 165:           end
 166:           resources :dashboard_apps, only: [:index, :show, :create, :update, :destroy]
 167:           namespace :channels do
 168:             resource :twilio_channel, only: [:create]
 169:           end
 170:           resources :conversations, only: [:index, :create, :show, :update, :destroy] do
 171:             collection do
 172:               get :meta
 173:               get :search
 174:               get :unread_counts, to: 'conversations/unread_counts#index'
 175:               post :filter
 176:             end
 177:             scope module: :conversations do
 178:               resources :messages, only: [:index, :create, :destroy, :update] do
 179:                 member do
 180:                   post :translate
 181:                   post :retry
 182:                 end
 183:               end
 184:               resource :contact_info_request, only: [:create]
 185:               resources :assignments, only: [:create]
 186:               resources :labels, only: [:create, :index]
 187:               resource :participants, only: [:show, :create, :update, :destroy]
 188:               resource :direct_uploads, only: [:create]
 189:               resource :draft_messages, only: [:show, :update, :destroy]
 190:             end
 191:             member do
 192:               post :mute
 193:               post :unmute
 194:               post :transcript
 195:               post :toggle_status
 196:               post :toggle_priority
 197:               post :toggle_typing_status
 198:               post :update_last_seen
 199:               post :unread
 200:               post :custom_attributes
 201:               post :destroy_custom_attributes
 202:               get :attachments
 203:               get :inbox_assistant
 204:             end
 205:           end
 207:           resources :search, only: [:index] do
 208:             collection do
 209:               get :conversations
 210:               get :messages
 211:               get :contacts
 212:               get :articles
 213:             end
 214:           end
 216:           resources :contacts, only: [:index, :show, :update, :create, :destroy] do
 217:             collection do
 218:               get :active
 219:               get :search
 220:               post :filter
 221:               post :import
 222:               post :export
 223:             end
 224:             member do
 225:               get :contactable_inboxes
 226:               post :destroy_custom_attributes
 227:               delete :avatar
 228:             end
 229:             scope module: :contacts do
 230:               resources :conversations, only: [:index]
 231:               resources :contact_inboxes, only: [:create]
 232:               resources :labels, only: [:create, :index]
 233:               resources :notes
 234:               get :attachments, to: 'attachments#index'
 235:             end
 236:           end
 237:           resources :data_imports, only: [:index, :show, :create] do
 238:             collection do
 239:               post :validate_source
 240:             end
 241:             member do
 242:               post :start
 243:               post :retry, action: :retry_import
 244:               post :abandon
 245:               get :error_logs
 246:               get :skip_logs
 247:             end
 248:           end
 249:           resources :csat_survey_responses, only: [:index] do
 250:             collection do
 251:               get :metrics
 252:               get :download
 253:             end
 254:           end
 255:           resources :custom_attribute_definitions, only: [:index, :show, :create, :update, :destroy]
 256:           resources :custom_filters, only: [:index, :show, :create, :update, :destroy]
 257:           resource :branded_email_layout, only: [:show, :update]
 258:           resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
 259:             get :assignable_agents, on: :member
 260:             get :campaigns, on: :member
 261:             get :agent_bot, on: :member
 262:             get :message_templates, on: :member
 263:             post :set_agent_bot, on: :member
 264:             delete :avatar, on: :member
 265:             post :sync_templates, on: :member
 266:             put :whatsapp_business_management_token, on: :member
 267:             get :health, on: :member
 268:             post :register_webhook, on: :member
 269:             post :reset_secret, on: :member
 270:             post :rotate_hmac_token, on: :member
 272:             resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
 273:               post :analyze, on: :collection
 274:             end
 275:           end
 277:           resources :inbox_members, only: [:create, :show], param: :inbox_id do
 278:             collection do
 279:               delete :destroy
 280:               patch :update
 281:             end
 282:           end
 283:           resources :labels, only: [:index, :show, :create, :update, :destroy]
 285:           resources :notifications, only: [:index, :update, :destroy] do
 286:             collection do
 287:               post :read_all
 288:               get :unread_count
 289:               post :destroy_all
 290:             end
 291:             member do
 292:               post :snooze
 293:               post :unread
 294:             end
 295:           end
 296:           resource :notification_settings, only: [:show, :update]
 298:           resources :teams do
 299:             resources :team_members, only: [:index, :create] do
 300:               collection do
 301:                 delete :destroy
 302:                 patch :update
 303:               end
 304:             end
 305:           end
 308:           resources :assignment_policies do
 309:             resources :inboxes, only: [:index, :create, :destroy], module: :assignment_policies
 310:           end
 312:           resources :inboxes, only: [] do
 313:             resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
 314:           end
 316:           namespace :twitter do
 317:             resource :authorization, only: [:create]
 318:           end
 320:           namespace :microsoft do
 321:             resource :authorization, only: [:create]
 322:           end
 324:           namespace :google do
 325:             resource :authorization, only: [:create]
 326:           end
 328:           namespace :instagram do
 329:             resource :authorization, only: [:create]
 330:           end
 332:           namespace :tiktok do
 333:             resource :authorization, only: [:create]
 334:           end
 336:           namespace :notion do
 337:             resource :authorization, only: [:create]
 338:           end
 340:           namespace :whatsapp do
 341:             resource :authorization, only: [:create]
 342:             post 'manual/preview', to: 'manual_setup#preview'
 343:             post 'manual/connect', to: 'manual_setup#connect'
 344:             get 'manual/:inbox_id/webhook_status', to: 'manual_setup#webhook_status'
 345:             post 'manual/:inbox_id/setup_webhook', to: 'manual_setup#setup_webhook'
 346:           end
 348:           resources :webhooks, only: [:index, :create, :update, :destroy]
 349:           namespace :integrations do
 350:             resources :apps, only: [:index, :show]
 351:             resources :hooks, only: [:show, :create, :update, :destroy] do
 352:               member do
 353:                 post :process_event
 354:               end
 355:             end
 356:             resource :slack, only: [:create, :update, :destroy], controller: 'slack' do
 357:               member do
 358:                 get :list_all_channels
 359:               end
 360:             end
 361:             resource :dyte, controller: 'dyte', only: [] do
 362:               collection do
 363:                 post :create_a_meeting
 364:                 post :add_participant_to_meeting
 365:               end
 366:             end
 367:             resource :shopify, controller: 'shopify', only: [:destroy] do
 368:               collection do
 369:                 post :auth
 370:                 get :orders
 371:               end
 372:             end
 373:             resource :linear, controller: 'linear', only: [] do
 374:               collection do
 375:                 delete :destroy
 376:                 get :teams
 377:                 get :team_entities
 378:                 post :create_issue
 379:                 post :link_issue
 380:                 post :unlink_issue
 381:                 get :search_issue
 382:                 get :linked_issues
 383:               end
 384:             end
 385:             resource :notion, controller: 'notion', only: [] do
 386:               collection do
 387:                 delete :destroy
 388:               end
 389:             end
 390:           end
 391:           resources :portals do
 392:             member do
 393:               patch :archive
 394:               delete :logo
 395:               post :send_instructions
 396:               get :ssl_status
 397:             end
 398:             resources :categories do
 399:               post :reorder, on: :collection
 400:             end
 401:             namespace :articles do
 402:               resource :bulk_actions, only: [] do
 403:                 post :translate
 404:                 patch :update_status
 405:                 patch :update_category
 406:                 delete :delete_articles
 407:               end
 408:             end
 409:             resources :articles do
 410:               post :reorder, on: :collection
 411:             end
 412:           end
 414:           resources :upload, only: [:create]
 415:         end
 416:       end
 420:       namespace :integrations do
 421:         resources :webhooks, only: [:create]
 422:       end
 424:       resource :profile, only: [:show, :update] do
 425:         delete :avatar, on: :collection
 426:         member do
 427:           post :availability
 428:           post :auto_offline
 429:           put :set_active_account
 430:           post :resend_confirmation
 431:           post :reset_access_token
 432:         end
 435:         scope module: 'profile' do
 436:           resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
 437:             post :verify
 438:             post :backup_codes
 439:           end
 440:           resources :sessions, only: [:index, :destroy]
 441:         end
 442:       end
 444:       resource :notification_subscriptions, only: [:create, :destroy]
 446:       namespace :widget do
 447:         resource :direct_uploads, only: [:create]
 448:         resource :config, only: [:create]
 449:         resources :campaigns, only: [:index]
 450:         resources :events, only: [:create]
 451:         resources :messages, only: [:index, :create, :update]
 452:         resources :conversations, only: [:index, :create] do
 453:           collection do
 454:             post :destroy_custom_attributes
 455:             post :set_custom_attributes
 456:             post :update_last_seen
 457:             post :toggle_typing
 458:             post :transcript
 459:             get  :toggle_status
 460:           end
 461:         end
 462:         resource :contact, only: [:show, :update] do
 463:           collection do
 464:             post :destroy_custom_attributes
 465:             patch :set_user
 466:           end
 467:         end
 468:         resources :inbox_members, only: [:index]
 469:         resources :labels, only: [:create, :destroy]
 470:         namespace :integrations do
 471:           resource :dyte, controller: 'dyte', only: [] do
 472:             collection do
 473:               post :add_participant_to_meeting
 474:             end
 475:           end
 476:         end
 477:       end
 478:     end
 480:     namespace :v2 do
 481:       resources :accounts, only: [:create] do
 482:         scope module: :accounts do
 483:           resources :summary_reports, only: [] do
 484:             collection do
 485:               get :agent
 486:               get :team
 487:               get :inbox
 488:               get :label
 489:               get :channel
 490:             end
 491:           end
 492:           resources :reports, only: [:index] do
 493:             collection do
 494:               get :summary
 495:               get :bot_summary
 496:               get :agents
 497:               get :inboxes
 498:               get :labels
 499:               get :teams
 500:               get :conversations
 501:               get :conversations_summary
 502:               get :conversation_traffic
 503:               get :drilldown
 504:               get :bot_metrics
 505:               get :inbox_label_matrix
 506:               get :first_response_time_distribution
 507:               get :outgoing_messages_count
 508:             end
 509:           end
 510:           resource :year_in_review, only: [:show]
 511:           resources :live_reports, only: [] do
 512:             collection do
 513:               get :conversation_metrics
 514:               get :grouped_conversation_metrics
 515:             end
 516:           end
 517:         end
 518:       end
 519:     end
 520:   end
 524:   namespace :platform, defaults: { format: 'json' } do
 525:     namespace :api do
 526:       namespace :v1 do
 527:         resources :users, only: [:create, :show, :update, :destroy] do
 528:           member do
 529:             get :login
 530:             post :token
 531:           end
 532:         end
 533:         resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 534:           delete :avatar, on: :member
 535:         end
 536:         resources :accounts, only: [:index, :create, :show, :update, :destroy] do
 537:           resources :account_users, only: [:index, :create] do
 538:             collection do
 539:               delete :destroy
 540:             end
 541:           end
 542:           resources :email_channel_migrations, only: [:create]
 543:         end
 544:       end
 545:     end
 546:   end
 550:   namespace :public, defaults: { format: 'json' } do
 551:     namespace :api do
 552:       namespace :v1 do
 553:         resources :inboxes do
 554:           scope module: :inboxes do
 555:             resources :contacts, only: [:create, :show, :update] do
 556:               resources :conversations, only: [:index, :create, :show] do
 557:                 member do
 558:                   post :toggle_status
 559:                   post :toggle_typing
 560:                   post :update_last_seen
 561:                 end
 563:                 resources :messages, only: [:index, :create, :update]
 564:               end
 565:             end
 566:           end
 567:         end
 569:         resources :csat_survey, only: [:show, :update]
 570:       end
 571:     end
 572:   end
 574:   get 'hc/:slug', to: 'public/api/v1/portals#show'
 575:   get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
 576:   get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
 577:   get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
 578:   get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index'
 579:   get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
 580:   get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
 581:   get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
 582:   get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
 583:   get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
 584:                                             defaults: { format: :md }
 585:   get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article
 589:   scope path: 'app', as: 'app' do
 590:     resources :accounts, only: [:show] do
 591:       resources :conversations, only: [:show]
 592:     end
 593:   end
 597:   mount Facebook::Messenger::Server, at: 'bot'
 598:   get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
 599:   post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
 600:   post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
 601:   post 'webhooks/telegram', to: 'webhooks/telegram#process_payload'
 603:   post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
 604:   post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
 605:   get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
 606:   post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
 607:   get 'webhooks/instagram', to: 'webhooks/instagram#verify'
 608:   post 'webhooks/instagram', to: 'webhooks/instagram#events'
 609:   post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
 610:   post 'webhooks/shopify', to: 'webhooks/shopify#events'
 612:   namespace :twitter do
 613:     resource :callback, only: [:show]
 614:   end
 616:   namespace :linear do
 617:     resource :callback, only: [:show]
 618:   end
 620:   namespace :shopify do
 621:     resource :callback, only: [:show]
 622:   end
 624:   namespace :twilio do
 625:     resources :callback, only: [:create]
 626:     resources :delivery_status, only: [:create]
 627:   end
 629:   get 'microsoft/callback', to: 'microsoft/callbacks#show'
 630:   get 'google/callback', to: 'google/callbacks#show'
 631:   get 'ai_agents/google_sheets/callback', to: 'ai_agents/google_sheets_callbacks#show'
 632:   get 'instagram/callback', to: 'instagram/callbacks#show'
 633:   get 'tiktok/callback', to: 'tiktok/callbacks#show'
 634:   get 'notion/callback', to: 'notion/callbacks#show'
 637:   get '.well-known/assetlinks.json' => 'android_app#assetlinks'
 638:   get '.well-known/apple-app-site-association' => 'apple_app#site_association'
 639:   get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
 643:   require 'sidekiq/web'
 644:   require 'sidekiq/cron/web'
 646:   devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' }
 647:   devise_scope :super_admin do
 648:     get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
 649:     namespace :super_admin do
 650:       root to: 'dashboard#index'
 652:       resource :app_config, only: [:show, :create]
 653:       resource :push_diagnostics, only: [:show, :create] do
 654:         post :destroy_subscriptions, on: :collection
 655:       end
 658:       resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 659:         post :seed, on: :member
 660:         post :reset_cache, on: :member
 661:       end
 662:       resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 663:         delete :avatar, on: :member, action: :destroy_avatar
 664:         post :resend_confirmation, on: :member
 665:       end
 667:       resources :access_tokens, only: [:index, :show]
 668:       resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
 669:       resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 670:         delete :avatar, on: :member, action: :destroy_avatar
 671:       end
 672:       resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
 673:       resources :platform_banners
 674:       resource :instance_status, only: [:show]
 675:       resources :ai_request_logs, only: [:index, :show]
 677:       resources :account_features, only: [:update], param: :name
 678:       resource :settings, only: [:show] do
 679:         get :refresh, on: :collection
 680:       end
 683:       resources :account_users, only: [:new, :create, :show, :destroy]
 684:     end
 685:     authenticated :super_admin do
 686:       mount Sidekiq::Web => '/monitoring/sidekiq'
 687:     end
 688:   end
 690:   namespace :installation do
 691:     get 'onboarding', to: 'onboarding#index'
 692:     post 'onboarding', to: 'onboarding#create'
 693:   end
 697:   get '/swagger/*path', to: 'swagger#respond'
 698:   get '/swagger', to: 'swagger#respond'
 702:   resources :widget_tests, only: [:index] unless Rails.env.production?
 703: end
```

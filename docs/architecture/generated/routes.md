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
 106:                   post :bulk_update_category
 107:                   get :template, to: 'product_imports#template'
 108:                   get :export
 109:                 end
 110:                 member do
 111:                   post :variants, action: :create_variant
 112:                   post :archive
 113:                   post :restore
 114:                   post :convert
 115:                   post :move
 116:                   get :history
 117:                 end
 118:               end
 119:               resources :product_options, only: [:index, :create, :update, :destroy]
 120:               resources :product_imports, only: [:index, :create, :show, :destroy] do
 121:                 post :confirm, on: :member
 122:               end
 123:               resources :promotions, only: [:index, :create, :update, :destroy] do
 124:                 post :bulk_destroy, on: :collection
 125:               end
 126:               resources :inboxes, only: [:update] do
 127:                 get :open_conversations, on: :member
 128:               end
 129:               resource :google_sheets, only: [:show, :update, :destroy] do
 130:                 post :authorization
 131:                 post :test_connection
 132:               end
 133:             end
 134:           end
 135:           resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 136:             delete :avatar, on: :member
 137:             post :reset_access_token, on: :member
 138:             post :reset_secret, on: :member
 139:           end
 140:           resources :contact_inboxes, only: [] do
 141:             collection do
 142:               post :filter
 143:             end
 144:           end
 145:           resources :assignable_agents, only: [:index]
 146:           resources :callbacks, only: [] do
 147:             collection do
 148:               post :register_facebook_page
 149:               get :register_facebook_page
 150:               post :facebook_pages
 151:               post :reauthorize_page
 152:             end
 153:           end
 154:           resources :canned_responses, only: [:index, :create, :update, :destroy]
 155:           resources :automation_rules, only: [:index, :create, :show, :update, :destroy] do
 156:             post :clone
 157:           end
 158:           resources :macros, only: [:index, :create, :show, :update, :destroy] do
 159:             post :execute, on: :member
 160:           end
 161:           resources :campaigns, only: [:index, :create, :show, :update, :destroy] do
 162:             scope module: :campaigns do
 163:               get 'analytics/metrics', to: 'analytics#metrics'
 164:               get 'analytics/contacts', to: 'analytics#contacts'
 165:             end
 166:           end
 167:           resources :dashboard_apps, only: [:index, :show, :create, :update, :destroy]
 168:           namespace :channels do
 169:             resource :twilio_channel, only: [:create]
 170:           end
 171:           resources :conversations, only: [:index, :create, :show, :update, :destroy] do
 172:             collection do
 173:               get :meta
 174:               get :search
 175:               get :unread_counts, to: 'conversations/unread_counts#index'
 176:               post :filter
 177:             end
 178:             scope module: :conversations do
 179:               resources :messages, only: [:index, :create, :destroy, :update] do
 180:                 member do
 181:                   post :translate
 182:                   post :retry
 183:                 end
 184:               end
 185:               resource :contact_info_request, only: [:create]
 186:               resources :assignments, only: [:create]
 187:               resources :labels, only: [:create, :index]
 188:               resource :participants, only: [:show, :create, :update, :destroy]
 189:               resource :direct_uploads, only: [:create]
 190:               resource :draft_messages, only: [:show, :update, :destroy]
 191:             end
 192:             member do
 193:               post :mute
 194:               post :unmute
 195:               post :transcript
 196:               post :toggle_status
 197:               post :toggle_priority
 198:               post :toggle_typing_status
 199:               post :update_last_seen
 200:               post :unread
 201:               post :custom_attributes
 202:               post :destroy_custom_attributes
 203:               get :attachments
 204:               get :inbox_assistant
 205:             end
 206:           end
 208:           resources :search, only: [:index] do
 209:             collection do
 210:               get :conversations
 211:               get :messages
 212:               get :contacts
 213:               get :articles
 214:             end
 215:           end
 217:           resources :contacts, only: [:index, :show, :update, :create, :destroy] do
 218:             collection do
 219:               get :active
 220:               get :search
 221:               post :filter
 222:               post :import
 223:               post :export
 224:             end
 225:             member do
 226:               get :contactable_inboxes
 227:               post :destroy_custom_attributes
 228:               delete :avatar
 229:             end
 230:             scope module: :contacts do
 231:               resources :conversations, only: [:index]
 232:               resources :contact_inboxes, only: [:create]
 233:               resources :labels, only: [:create, :index]
 234:               resources :notes
 235:               get :attachments, to: 'attachments#index'
 236:             end
 237:           end
 238:           resources :data_imports, only: [:index, :show, :create] do
 239:             collection do
 240:               post :validate_source
 241:             end
 242:             member do
 243:               post :start
 244:               post :retry, action: :retry_import
 245:               post :abandon
 246:               get :error_logs
 247:               get :skip_logs
 248:             end
 249:           end
 250:           resources :csat_survey_responses, only: [:index] do
 251:             collection do
 252:               get :metrics
 253:               get :download
 254:             end
 255:           end
 256:           resources :custom_attribute_definitions, only: [:index, :show, :create, :update, :destroy]
 257:           resources :custom_filters, only: [:index, :show, :create, :update, :destroy]
 258:           resource :branded_email_layout, only: [:show, :update]
 259:           resources :inboxes, only: [:index, :show, :create, :update, :destroy] do
 260:             get :assignable_agents, on: :member
 261:             get :campaigns, on: :member
 262:             get :agent_bot, on: :member
 263:             get :message_templates, on: :member
 264:             post :set_agent_bot, on: :member
 265:             delete :avatar, on: :member
 266:             post :sync_templates, on: :member
 267:             put :whatsapp_business_management_token, on: :member
 268:             get :health, on: :member
 269:             post :register_webhook, on: :member
 270:             post :reset_secret, on: :member
 271:             post :rotate_hmac_token, on: :member
 273:             resource :csat_template, only: [:show, :create], controller: 'inbox_csat_templates' do
 274:               post :analyze, on: :collection
 275:             end
 276:           end
 278:           resources :inbox_members, only: [:create, :show], param: :inbox_id do
 279:             collection do
 280:               delete :destroy
 281:               patch :update
 282:             end
 283:           end
 284:           resources :labels, only: [:index, :show, :create, :update, :destroy]
 286:           resources :notifications, only: [:index, :update, :destroy] do
 287:             collection do
 288:               post :read_all
 289:               get :unread_count
 290:               post :destroy_all
 291:             end
 292:             member do
 293:               post :snooze
 294:               post :unread
 295:             end
 296:           end
 297:           resource :notification_settings, only: [:show, :update]
 299:           resources :teams do
 300:             resources :team_members, only: [:index, :create] do
 301:               collection do
 302:                 delete :destroy
 303:                 patch :update
 304:               end
 305:             end
 306:           end
 309:           resources :assignment_policies do
 310:             resources :inboxes, only: [:index, :create, :destroy], module: :assignment_policies
 311:           end
 313:           resources :inboxes, only: [] do
 314:             resource :assignment_policy, only: [:show, :create, :destroy], module: :inboxes
 315:           end
 317:           namespace :twitter do
 318:             resource :authorization, only: [:create]
 319:           end
 321:           namespace :microsoft do
 322:             resource :authorization, only: [:create]
 323:           end
 325:           namespace :google do
 326:             resource :authorization, only: [:create]
 327:           end
 329:           namespace :instagram do
 330:             resource :authorization, only: [:create]
 331:           end
 333:           namespace :tiktok do
 334:             resource :authorization, only: [:create]
 335:           end
 337:           namespace :notion do
 338:             resource :authorization, only: [:create]
 339:           end
 341:           namespace :whatsapp do
 342:             resource :authorization, only: [:create]
 343:             post 'manual/preview', to: 'manual_setup#preview'
 344:             post 'manual/connect', to: 'manual_setup#connect'
 345:             get 'manual/:inbox_id/webhook_status', to: 'manual_setup#webhook_status'
 346:             post 'manual/:inbox_id/setup_webhook', to: 'manual_setup#setup_webhook'
 347:           end
 349:           resources :webhooks, only: [:index, :create, :update, :destroy]
 350:           namespace :integrations do
 351:             resources :apps, only: [:index, :show]
 352:             resources :hooks, only: [:show, :create, :update, :destroy] do
 353:               member do
 354:                 post :process_event
 355:               end
 356:             end
 357:             resource :slack, only: [:create, :update, :destroy], controller: 'slack' do
 358:               member do
 359:                 get :list_all_channels
 360:               end
 361:             end
 362:             resource :dyte, controller: 'dyte', only: [] do
 363:               collection do
 364:                 post :create_a_meeting
 365:                 post :add_participant_to_meeting
 366:               end
 367:             end
 368:             resource :shopify, controller: 'shopify', only: [:destroy] do
 369:               collection do
 370:                 post :auth
 371:                 get :orders
 372:               end
 373:             end
 374:             resource :linear, controller: 'linear', only: [] do
 375:               collection do
 376:                 delete :destroy
 377:                 get :teams
 378:                 get :team_entities
 379:                 post :create_issue
 380:                 post :link_issue
 381:                 post :unlink_issue
 382:                 get :search_issue
 383:                 get :linked_issues
 384:               end
 385:             end
 386:             resource :notion, controller: 'notion', only: [] do
 387:               collection do
 388:                 delete :destroy
 389:               end
 390:             end
 391:           end
 392:           resources :portals do
 393:             member do
 394:               patch :archive
 395:               delete :logo
 396:               post :send_instructions
 397:               get :ssl_status
 398:             end
 399:             resources :categories do
 400:               post :reorder, on: :collection
 401:             end
 402:             namespace :articles do
 403:               resource :bulk_actions, only: [] do
 404:                 post :translate
 405:                 patch :update_status
 406:                 patch :update_category
 407:                 delete :delete_articles
 408:               end
 409:             end
 410:             resources :articles do
 411:               post :reorder, on: :collection
 412:             end
 413:           end
 415:           resources :upload, only: [:create]
 416:         end
 417:       end
 421:       namespace :integrations do
 422:         resources :webhooks, only: [:create]
 423:       end
 425:       resource :profile, only: [:show, :update] do
 426:         delete :avatar, on: :collection
 427:         member do
 428:           post :availability
 429:           post :auto_offline
 430:           put :set_active_account
 431:           post :resend_confirmation
 432:           post :reset_access_token
 433:         end
 436:         scope module: 'profile' do
 437:           resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
 438:             post :verify
 439:             post :backup_codes
 440:           end
 441:           resources :sessions, only: [:index, :destroy]
 442:         end
 443:       end
 445:       resource :notification_subscriptions, only: [:create, :destroy]
 447:       namespace :widget do
 448:         resource :direct_uploads, only: [:create]
 449:         resource :config, only: [:create]
 450:         resources :campaigns, only: [:index]
 451:         resources :events, only: [:create]
 452:         resources :messages, only: [:index, :create, :update]
 453:         resources :conversations, only: [:index, :create] do
 454:           collection do
 455:             post :destroy_custom_attributes
 456:             post :set_custom_attributes
 457:             post :update_last_seen
 458:             post :toggle_typing
 459:             post :transcript
 460:             get  :toggle_status
 461:           end
 462:         end
 463:         resource :contact, only: [:show, :update] do
 464:           collection do
 465:             post :destroy_custom_attributes
 466:             patch :set_user
 467:           end
 468:         end
 469:         resources :inbox_members, only: [:index]
 470:         resources :labels, only: [:create, :destroy]
 471:         namespace :integrations do
 472:           resource :dyte, controller: 'dyte', only: [] do
 473:             collection do
 474:               post :add_participant_to_meeting
 475:             end
 476:           end
 477:         end
 478:       end
 479:     end
 481:     namespace :v2 do
 482:       resources :accounts, only: [:create] do
 483:         scope module: :accounts do
 484:           resources :summary_reports, only: [] do
 485:             collection do
 486:               get :agent
 487:               get :team
 488:               get :inbox
 489:               get :label
 490:               get :channel
 491:             end
 492:           end
 493:           resources :reports, only: [:index] do
 494:             collection do
 495:               get :summary
 496:               get :bot_summary
 497:               get :agents
 498:               get :inboxes
 499:               get :labels
 500:               get :teams
 501:               get :conversations
 502:               get :conversations_summary
 503:               get :conversation_traffic
 504:               get :drilldown
 505:               get :bot_metrics
 506:               get :inbox_label_matrix
 507:               get :first_response_time_distribution
 508:               get :outgoing_messages_count
 509:             end
 510:           end
 511:           resource :year_in_review, only: [:show]
 512:           resources :live_reports, only: [] do
 513:             collection do
 514:               get :conversation_metrics
 515:               get :grouped_conversation_metrics
 516:             end
 517:           end
 518:         end
 519:       end
 520:     end
 521:   end
 525:   namespace :platform, defaults: { format: 'json' } do
 526:     namespace :api do
 527:       namespace :v1 do
 528:         resources :users, only: [:create, :show, :update, :destroy] do
 529:           member do
 530:             get :login
 531:             post :token
 532:           end
 533:         end
 534:         resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 535:           delete :avatar, on: :member
 536:         end
 537:         resources :accounts, only: [:index, :create, :show, :update, :destroy] do
 538:           resources :account_users, only: [:index, :create] do
 539:             collection do
 540:               delete :destroy
 541:             end
 542:           end
 543:           resources :email_channel_migrations, only: [:create]
 544:         end
 545:       end
 546:     end
 547:   end
 551:   namespace :public, defaults: { format: 'json' } do
 552:     namespace :api do
 553:       namespace :v1 do
 554:         resources :inboxes do
 555:           scope module: :inboxes do
 556:             resources :contacts, only: [:create, :show, :update] do
 557:               resources :conversations, only: [:index, :create, :show] do
 558:                 member do
 559:                   post :toggle_status
 560:                   post :toggle_typing
 561:                   post :update_last_seen
 562:                 end
 564:                 resources :messages, only: [:index, :create, :update]
 565:               end
 566:             end
 567:           end
 568:         end
 570:         resources :csat_survey, only: [:show, :update]
 571:       end
 572:     end
 573:   end
 575:   get 'hc/:slug', to: 'public/api/v1/portals#show'
 576:   get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
 577:   get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
 578:   get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
 579:   get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index'
 580:   get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
 581:   get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
 582:   get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
 583:   get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
 584:   get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
 585:                                             defaults: { format: :md }
 586:   get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article
 590:   scope path: 'app', as: 'app' do
 591:     resources :accounts, only: [:show] do
 592:       resources :conversations, only: [:show]
 593:     end
 594:   end
 598:   mount Facebook::Messenger::Server, at: 'bot'
 599:   get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
 600:   post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
 601:   post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
 602:   post 'webhooks/telegram', to: 'webhooks/telegram#process_payload'
 604:   post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
 605:   post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
 606:   get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
 607:   post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
 608:   get 'webhooks/instagram', to: 'webhooks/instagram#verify'
 609:   post 'webhooks/instagram', to: 'webhooks/instagram#events'
 610:   post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
 611:   post 'webhooks/shopify', to: 'webhooks/shopify#events'
 613:   namespace :twitter do
 614:     resource :callback, only: [:show]
 615:   end
 617:   namespace :linear do
 618:     resource :callback, only: [:show]
 619:   end
 621:   namespace :shopify do
 622:     resource :callback, only: [:show]
 623:   end
 625:   namespace :twilio do
 626:     resources :callback, only: [:create]
 627:     resources :delivery_status, only: [:create]
 628:   end
 630:   get 'microsoft/callback', to: 'microsoft/callbacks#show'
 631:   get 'google/callback', to: 'google/callbacks#show'
 632:   get 'ai_agents/google_sheets/callback', to: 'ai_agents/google_sheets_callbacks#show'
 633:   get 'instagram/callback', to: 'instagram/callbacks#show'
 634:   get 'tiktok/callback', to: 'tiktok/callbacks#show'
 635:   get 'notion/callback', to: 'notion/callbacks#show'
 638:   get '.well-known/assetlinks.json' => 'android_app#assetlinks'
 639:   get '.well-known/apple-app-site-association' => 'apple_app#site_association'
 640:   get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
 644:   require 'sidekiq/web'
 645:   require 'sidekiq/cron/web'
 647:   devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' }
 648:   devise_scope :super_admin do
 649:     get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
 650:     namespace :super_admin do
 651:       root to: 'dashboard#index'
 653:       resource :app_config, only: [:show, :create]
 654:       resource :push_diagnostics, only: [:show, :create] do
 655:         post :destroy_subscriptions, on: :collection
 656:       end
 659:       resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 660:         post :seed, on: :member
 661:         post :reset_cache, on: :member
 662:       end
 663:       resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 664:         delete :avatar, on: :member, action: :destroy_avatar
 665:         post :resend_confirmation, on: :member
 666:       end
 668:       resources :access_tokens, only: [:index, :show]
 669:       resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
 670:       resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 671:         delete :avatar, on: :member, action: :destroy_avatar
 672:       end
 673:       resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
 674:       resources :platform_banners
 675:       resource :instance_status, only: [:show]
 676:       resources :ai_request_logs, only: [:index, :show]
 678:       resources :account_features, only: [:update], param: :name
 679:       resource :settings, only: [:show] do
 680:         get :refresh, on: :collection
 681:       end
 684:       resources :account_users, only: [:new, :create, :show, :destroy]
 685:     end
 686:     authenticated :super_admin do
 687:       mount Sidekiq::Web => '/monitoring/sidekiq'
 688:     end
 689:   end
 691:   namespace :installation do
 692:     get 'onboarding', to: 'onboarding#index'
 693:     post 'onboarding', to: 'onboarding#create'
 694:   end
 698:   get '/swagger/*path', to: 'swagger#respond'
 699:   get '/swagger', to: 'swagger#respond'
 703:   resources :widget_tests, only: [:index] unless Rails.env.production?
 704: end
```

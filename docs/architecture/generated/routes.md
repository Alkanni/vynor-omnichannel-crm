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
 233:               resources :notes, except: [:new, :edit]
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
 298:           resources :teams, except: [:new, :edit] do
 299:             resources :team_members, only: [:index, :create] do
 300:               collection do
 301:                 delete :destroy
 302:                 patch :update
 303:               end
 304:             end
 305:           end
 308:           resources :assignment_policies, except: [:new, :edit] do
 309:             resources :inboxes, only: [:index], module: :assignment_policies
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
 351:             resources :hooks, only: [:create, :update, :destroy] do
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
 391:           resources :portals, except: [:new, :edit] do
 392:             member do
 393:               delete :logo
 394:               post :send_instructions
 395:             end
 396:             resources :categories, except: [:new, :edit] do
 397:               post :reorder, on: :collection
 398:             end
 399:             namespace :articles do
 400:               resource :bulk_actions, only: [] do
 401:                 post :translate
 402:                 patch :update_status
 403:                 patch :update_category
 404:                 delete :delete_articles
 405:               end
 406:             end
 407:             resources :articles, except: [:new] do
 408:               post :reorder, on: :collection
 409:             end
 410:           end
 412:           resources :upload, only: [:create]
 413:         end
 414:       end
 418:       namespace :integrations do
 419:         resources :webhooks, only: [:create]
 420:       end
 422:       resource :profile, only: [:show, :update] do
 423:         delete :avatar, on: :collection
 424:         member do
 425:           post :availability
 426:           post :auto_offline
 427:           put :set_active_account
 428:           post :resend_confirmation
 429:           post :reset_access_token
 430:         end
 433:         scope module: 'profile' do
 434:           resource :mfa, controller: 'mfa', only: [:show, :create, :destroy] do
 435:             post :verify
 436:             post :backup_codes
 437:           end
 438:           resources :sessions, only: [:index, :destroy]
 439:         end
 440:       end
 442:       resource :notification_subscriptions, only: [:create, :destroy]
 444:       namespace :widget do
 445:         resource :direct_uploads, only: [:create]
 446:         resource :config, only: [:create]
 447:         resources :campaigns, only: [:index]
 448:         resources :events, only: [:create]
 449:         resources :messages, only: [:index, :create, :update]
 450:         resources :conversations, only: [:index, :create] do
 451:           collection do
 452:             post :destroy_custom_attributes
 453:             post :set_custom_attributes
 454:             post :update_last_seen
 455:             post :toggle_typing
 456:             post :transcript
 457:             get  :toggle_status
 458:           end
 459:         end
 460:         resource :contact, only: [:show, :update] do
 461:           collection do
 462:             post :destroy_custom_attributes
 463:             patch :set_user
 464:           end
 465:         end
 466:         resources :inbox_members, only: [:index]
 467:         resources :labels, only: [:create, :destroy]
 468:         namespace :integrations do
 469:           resource :dyte, controller: 'dyte', only: [] do
 470:             collection do
 471:               post :add_participant_to_meeting
 472:             end
 473:           end
 474:         end
 475:       end
 476:     end
 478:     namespace :v2 do
 479:       resources :accounts, only: [:create] do
 480:         scope module: :accounts do
 481:           resources :summary_reports, only: [] do
 482:             collection do
 483:               get :agent
 484:               get :team
 485:               get :inbox
 486:               get :label
 487:               get :channel
 488:             end
 489:           end
 490:           resources :reports, only: [:index] do
 491:             collection do
 492:               get :summary
 493:               get :bot_summary
 494:               get :agents
 495:               get :inboxes
 496:               get :labels
 497:               get :teams
 498:               get :conversations
 499:               get :conversations_summary
 500:               get :conversation_traffic
 501:               get :drilldown
 502:               get :bot_metrics
 503:               get :inbox_label_matrix
 504:               get :first_response_time_distribution
 505:               get :outgoing_messages_count
 506:             end
 507:           end
 508:           resources :live_reports, only: [] do
 509:             collection do
 510:               get :conversation_metrics
 511:               get :grouped_conversation_metrics
 512:             end
 513:           end
 514:         end
 515:       end
 516:     end
 517:   end
 521:   namespace :platform, defaults: { format: 'json' } do
 522:     namespace :api do
 523:       namespace :v1 do
 524:         resources :users, only: [:create, :show, :update, :destroy] do
 525:           member do
 526:             get :login
 527:             post :token
 528:           end
 529:         end
 530:         resources :agent_bots, only: [:index, :create, :show, :update, :destroy] do
 531:           delete :avatar, on: :member
 532:         end
 533:         resources :accounts, only: [:index, :create, :show, :update, :destroy] do
 534:           resources :account_users, only: [:index, :create] do
 535:             collection do
 536:               delete :destroy
 537:             end
 538:           end
 539:           resources :email_channel_migrations, only: [:create]
 540:         end
 541:       end
 542:     end
 543:   end
 547:   namespace :public, defaults: { format: 'json' } do
 548:     namespace :api do
 549:       namespace :v1 do
 550:         resources :inboxes, only: [:show] do
 551:           scope module: :inboxes do
 552:             resources :contacts, only: [:create, :show, :update] do
 553:               resources :conversations, only: [:index, :create, :show] do
 554:                 member do
 555:                   post :toggle_status
 556:                   post :toggle_typing
 557:                   post :update_last_seen
 558:                 end
 560:                 resources :messages, only: [:index, :create, :update]
 561:               end
 562:             end
 563:           end
 564:         end
 566:         resources :csat_survey, only: [:show, :update]
 567:       end
 568:     end
 569:   end
 571:   get 'hc/:slug', to: 'public/api/v1/portals#show'
 572:   get 'hc/:slug/sitemap.xml', to: 'public/api/v1/portals#sitemap'
 573:   get 'hc/:slug/:locale', to: 'public/api/v1/portals#show', as: :public_portal_locale
 574:   get 'hc/:slug/:locale/search', to: 'public/api/v1/portals/search#index', as: :portal_search
 575:   get 'hc/:slug/:locale/articles', to: 'public/api/v1/portals/articles#index'
 576:   get 'hc/:slug/:locale/categories', to: 'public/api/v1/portals/categories#index'
 577:   get 'hc/:slug/:locale/categories/:category_slug', to: 'public/api/v1/portals/categories#show', as: :public_portal_category
 578:   get 'hc/:slug/:locale/categories/:category_slug/articles', to: 'public/api/v1/portals/articles#index'
 579:   get 'hc/:slug/articles/:article_slug.png', to: 'public/api/v1/portals/articles#tracking_pixel'
 580:   get 'hc/:slug/articles/:article_slug.md', to: 'public/api/v1/portals/articles#show_markdown', as: :public_portal_article_markdown,
 581:                                             defaults: { format: :md }
 582:   get 'hc/:slug/articles/:article_slug', to: 'public/api/v1/portals/articles#show', as: :public_portal_article
 586:   scope path: 'app', as: 'app' do
 587:     resources :accounts, only: [:show] do
 588:       resources :conversations, only: [:show]
 589:     end
 590:   end
 594:   mount Facebook::Messenger::Server, at: 'bot'
 595:   get 'webhooks/twitter', to: 'api/v1/webhooks#twitter_crc'
 596:   post 'webhooks/twitter', to: 'api/v1/webhooks#twitter_events'
 597:   post 'webhooks/line/:line_channel_id', to: 'webhooks/line#process_payload'
 598:   post 'webhooks/telegram', to: 'webhooks/telegram#process_payload'
 600:   post 'webhooks/telegram/:bot_token', to: 'webhooks/telegram#process_payload'
 601:   post 'webhooks/sms/:phone_number', to: 'webhooks/sms#process_payload'
 602:   get 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#verify'
 603:   post 'webhooks/whatsapp/:phone_number', to: 'webhooks/whatsapp#process_payload'
 604:   get 'webhooks/instagram', to: 'webhooks/instagram#verify'
 605:   post 'webhooks/instagram', to: 'webhooks/instagram#events'
 606:   post 'webhooks/tiktok', to: 'webhooks/tiktok#events'
 607:   post 'webhooks/shopify', to: 'webhooks/shopify#events'
 609:   namespace :twitter do
 610:     resource :callback, only: [:show]
 611:   end
 613:   namespace :linear do
 614:     resource :callback, only: [:show]
 615:   end
 617:   namespace :shopify do
 618:     resource :callback, only: [:show]
 619:   end
 621:   namespace :twilio do
 622:     resources :callback, only: [:create]
 623:     resources :delivery_status, only: [:create]
 624:   end
 626:   get 'microsoft/callback', to: 'microsoft/callbacks#show'
 627:   get 'google/callback', to: 'google/callbacks#show'
 628:   get 'ai_agents/google_sheets/callback', to: 'ai_agents/google_sheets_callbacks#show'
 629:   get 'instagram/callback', to: 'instagram/callbacks#show'
 630:   get 'tiktok/callback', to: 'tiktok/callbacks#show'
 631:   get 'notion/callback', to: 'notion/callbacks#show'
 634:   get '.well-known/assetlinks.json' => 'android_app#assetlinks'
 635:   get '.well-known/apple-app-site-association' => 'apple_app#site_association'
 636:   get '.well-known/microsoft-identity-association.json' => 'microsoft#identity_association'
 640:   require 'sidekiq/web'
 641:   require 'sidekiq/cron/web'
 643:   devise_for :super_admins, path: 'super_admin', controllers: { sessions: 'super_admin/devise/sessions' },
 644:                             skip: [:passwords, :registrations, :confirmations]
 645:   devise_scope :super_admin do
 646:     get 'super_admin/logout', to: 'super_admin/devise/sessions#destroy'
 647:     namespace :super_admin do
 648:       root to: 'dashboard#index'
 650:       resource :app_config, only: [:show, :create]
 651:       resource :push_diagnostics, only: [:show, :create] do
 652:         post :destroy_subscriptions, on: :collection
 653:       end
 656:       resources :accounts, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 657:         post :seed, on: :member
 658:         post :reset_cache, on: :member
 659:       end
 660:       resources :users, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 661:         delete :avatar, on: :member, action: :destroy_avatar
 662:         post :resend_confirmation, on: :member
 663:       end
 665:       resources :access_tokens, only: [:index, :show]
 666:       resources :installation_configs, only: [:index, :new, :create, :show, :edit, :update]
 667:       resources :agent_bots, only: [:index, :new, :create, :show, :edit, :update, :destroy] do
 668:         delete :avatar, on: :member, action: :destroy_avatar
 669:       end
 670:       resources :platform_apps, only: [:index, :new, :create, :show, :edit, :update, :destroy]
 671:       resources :platform_banners
 672:       resource :instance_status, only: [:show]
 673:       resources :ai_request_logs, only: [:index, :show]
 675:       resources :account_features, only: [:update], param: :name
 676:       resource :settings, only: [:show] do
 677:         get :refresh, on: :collection
 678:       end
 681:       resources :account_users, only: [:new, :create, :show, :destroy]
 682:     end
 683:     authenticated :super_admin do
 684:       mount Sidekiq::Web => '/monitoring/sidekiq'
 685:     end
 686:   end
 688:   namespace :installation do
 689:     get 'onboarding', to: 'onboarding#index'
 690:     post 'onboarding', to: 'onboarding#create'
 691:   end
 695:   get '/swagger/*path', to: 'swagger#respond'
 696:   get '/swagger', to: 'swagger#respond'
 700:   resources :widget_tests, only: [:index] unless Rails.env.production?
 701: end
```

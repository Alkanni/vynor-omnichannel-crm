# Fills an empty bench database with the navigation bench data (#341, see README.md), the data of the epic #336 baseline:
# 1 account, 10 users, 4 inboxes, 3,000 contacts, 4,000 conversations with about 64,000 messages (5 of them with 800),
# the AI agent "CS Bench" with 680 products and 500 bookings, and "QA Bench" with 1,544 Q&A and no products.
# Every choice comes from Random.new(42), so two runs on empty databases create the same rows; times count back from the
# moment it runs. It changes nothing when the database already has an account, and prints the counts either way.
# setup.sh runs it as `rails runner /navbench/seed.rb` with NAVBENCH_ADMIN_PASSWORD set.
#
# The bulk rows are inserted without callbacks on purpose, like a restored database: no jobs, notifications, or audits.
# rubocop:disable Rails/SkipsModelValidations
class NavbenchSeed
  DOMAIN = 'navbench.test'.freeze
  CONTACTS = 3_000
  CONVERSATIONS = 4_000
  # Conversations by position get the status of the first limit above it, the rest resolved: 800 open, then 100 pending.
  # The open and pending ones were active in the last 7 days, the resolved ones in the last year.
  CONVERSATION_LIMITS = { open: 800, pending: 900 }.freeze
  LONG_THREADS = 5 # the first conversations, with LONG_THREAD messages each
  LONG_THREAD = 800
  THREAD = 6..24
  MESSAGE_GAP = 3.minutes
  LINES = ['Halo kak, mau tanya harga servis AC', 'Baik kak, untuk servis AC 1 PK Rp150.000', 'Bisa booking hari Sabtu jam 10?',
           'Bisa kak, atas nama siapa?', 'Atas nama saya sendiri', 'Siap, sudah kami catat ya kak', 'Terima kasih', 'Sama-sama kak'].freeze
  BOOKINGS = 500
  # A roll of 0-99 gets the status of the first limit above it, the rest cancelled: 60% confirmed, 22% rescheduled.
  BOOKING_LIMITS = { confirmed: 60, rescheduled: 82 }.freeze
  SERVICES = ['Servis AC', 'Cuci AC', 'Isi Freon'].freeze
  PRODUCTS = 600
  VARIABLE_PRODUCTS = 20
  VARIANTS = %w[Kecil Sedang Besar].freeze
  CATEGORIES = 12
  QA = 1_544
  QA_WORDS = %w[servis cuci isi freon ac unit pk harga jam buka promo garansi teknisi kunjungan rumah kantor booking jadwal
                lokasi bayar transfer tunai member diskon paket pasang bongkar bocor dingin berisik remote filter].freeze
  BATCH = 5_000

  def initialize(admin_password)
    @admin_password = admin_password
    @rng = Random.new(42)
    @now = Time.current
  end

  def perform
    if Account.exists?
      puts 'navbench seed: the database already has data; nothing changed.'
    else
      ActiveRecord::Base.transaction { seed }
      # A fresh production install opens the installation onboarding until an account is set up through it.
      Redis::Alfred.delete(Redis::Alfred::CHATWOOT_INSTALLATION_ONBOARDING)
    end
    puts "navbench counts: #{counts.to_json}"
  end

  private

  attr_reader :rng, :now

  def seed
    @account = Account.create!(name: 'Navbench', locale: 'id')
    @account.enable_features!('bookings')
    seed_team
    seed_contacts
    seed_conversations
    seed_messages
    seed_catalog_agent
    seed_qa_agent
  end

  def pick(list)
    list[rng.rand(list.size)]
  end

  def first_below(limits, value, rest)
    limits.find { |_status, limit| value < limit }&.first || rest
  end

  def seed_team
    @admin = create_user('Admin Bench', "admin@#{DOMAIN}", @admin_password, :administrator)
    @users = [@admin] + (1..9).map { |n| create_user("Agent #{n}", "agent#{n}@#{DOMAIN}", "#{SecureRandom.hex(12)}Aa1!", :agent) }
    @inboxes = (1..3).map { |n| Inbox.create!(account: @account, name: "WhatsApp Cabang #{n}", channel: Channel::Api.create!(account: @account)) }
    @inboxes << Inbox.create!(account: @account, name: 'Website',
                              channel: Channel::WebWidget.create!(account: @account, website_url: "https://#{DOMAIN}"))
    @inboxes.product(@users).each { |inbox, user| InboxMember.create!(inbox: inbox, user: user) }
    (1..3).each { |n| Team.create!(account: @account, name: "tim #{n}") }
    (1..15).each { |n| Label.create!(account: @account, title: "label-#{n}") }
  end

  def create_user(name, email, password, role)
    user = User.new(name: name, email: email, password: password, password_confirmation: password)
    user.skip_confirmation!
    user.save!
    AccountUser.create!(account: @account, user: user, role: role)
    user
  end

  # Contact n talks in inbox n mod 4, through its own contact inbox.
  def seed_contacts
    contacts = (1..CONTACTS).map do |n|
      { account_id: @account.id, name: "Pelanggan #{n}", email: "pelanggan#{n}@#{DOMAIN}", phone_number: format('+62810%08d', n),
        created_at: now, updated_at: now }
    end
    contact_ids = Contact.insert_all!(contacts, returning: %w[id]).pluck('id')
    links = contact_ids.each_with_index.map do |contact_id, index|
      { contact_id: contact_id, inbox_id: @inboxes[index % @inboxes.size].id, source_id: "bench-#{index + 1}", created_at: now, updated_at: now }
    end
    link_ids = ContactInbox.insert_all!(links, returning: %w[id]).pluck('id')
    @contacts = contacts.zip(links, link_ids).map { |contact, link, link_id| link.merge(name: contact[:name], contact_inbox_id: link_id) }
  end

  # Conversation n belongs to contact n + 1, so the first 1,000 contacts have two. One in five has no assignee.
  def seed_conversations
    @threads = Array.new(CONVERSATIONS) { |index| thread_at(index) }
    rows = @threads.map do |thread|
      contact = thread[:contact]
      { account_id: @account.id, inbox_id: contact[:inbox_id], contact_id: contact[:contact_id], contact_inbox_id: contact[:contact_inbox_id],
        status: Conversation.statuses[thread[:status]], assignee_id: thread[:assignee]&.id, created_at: thread[:started_at],
        updated_at: thread[:last_at], last_activity_at: thread[:last_at] }
    end
    Conversation.insert_all!(rows, returning: %w[id]).pluck('id').each_with_index { |id, index| @threads[index][:id] = id }
  end

  def thread_at(index)
    size = index < LONG_THREADS ? LONG_THREAD : rng.rand(THREAD)
    status = first_below(CONVERSATION_LIMITS, index, :resolved)
    last_at = now - rng.rand(0..(status == :resolved ? 365 : 7) * 24 * 60).minutes
    assignee = rng.rand < 0.2 ? nil : pick(@users)
    { contact: @contacts[(index + 1) % CONTACTS], size: size, status: status, assignee: assignee, last_at: last_at,
      started_at: last_at - ((size - 1) * MESSAGE_GAP) }
  end

  # The contact writes first and the two sides take turns; the assignee answers, or the admin when there is none.
  def seed_messages
    @threads.flat_map { |thread| Array.new(thread[:size]) { |position| message_row(thread, position) } }
            .each_slice(BATCH) { |rows| Message.insert_all!(rows) }
  end

  def message_row(thread, position)
    incoming = position.even?
    at = thread[:started_at] + (position * MESSAGE_GAP)
    { account_id: @account.id, inbox_id: thread[:contact][:inbox_id], conversation_id: thread[:id],
      message_type: Message.message_types[incoming ? :incoming : :outgoing], content: "#{LINES[position % LINES.size]} (##{position + 1})",
      sender_type: incoming ? 'Contact' : 'User', sender_id: incoming ? thread[:contact][:contact_id] : (thread[:assignee] || @admin).id,
      status: Message.statuses[:sent], content_type: Message.content_types[:text], private: false, created_at: at, updated_at: at }
  end

  def seed_catalog_agent
    @agent = AiAgent.create!(account: @account, name: 'CS Bench')
    @inboxes.each { |inbox| AiAgentInbox.create!(ai_agent: @agent, inbox: inbox) }
    @categories = (1..CATEGORIES).map { |n| AiAgent::ProductOption.create!(ai_agent: @agent, kind: 'category', name: "Kategori #{n}") }
    seed_simple_products
    seed_variable_products
    seed_bookings
  end

  def seed_simple_products
    rows = (1..PRODUCTS).map do |n|
      { account_id: @account.id, ai_agent_id: @agent.id, name: "Produk #{n}", sku: format('PRD-%04d', n), description: "Deskripsi produk #{n}. " * 4,
        price: rng.rand(10..500) * 1000, stock: rng.rand(0..200), category_id: pick(@categories).id, product_type: 'simple', price_type: 'fixed',
        created_at: now, updated_at: now }
    end
    AiAgent::Product.insert_all!(rows)
  end

  # Through the model, which keeps a variable product and its variants consistent.
  def seed_variable_products
    (1..VARIABLE_PRODUCTS).each do |n|
      product = @agent.products.build(name: "Produk Varian #{n}", sku: format('VAR-%02d', n), product_type: 'variable',
                                      description: "Deskripsi produk varian #{n}.", category: pick(@categories))
      VARIANTS.each_with_index do |variant, index|
        product.build_variant(variant_name: variant, sku: format('VAR-%<n>02d-%<i>d', n: n, i: index + 1),
                              price: rng.rand(10..500) * 1000, price_type: 'fixed', stock: rng.rand(0..200))
      end
      product.save!
    end
  end

  # Spread from two months ago to two months ahead, so the default list (from today) has bookings in every status tab.
  def seed_bookings
    Booking.insert_all!(Array.new(BOOKINGS) { booking_row(pick(@threads)) })
  end

  def booking_row(thread)
    status = first_below(BOOKING_LIMITS, rng.rand(100), :cancelled)
    scheduled_at = (now.beginning_of_day + rng.rand(-60..60).days).change(hour: rng.rand(8..17))
    created_at = [scheduled_at - 3.days, now].min
    contact = thread[:contact]
    { account_id: @account.id, ai_agent_id: @agent.id, conversation_id: thread[:id], contact_id: contact[:contact_id],
      customer_name: contact[:name], service: pick(SERVICES), status: Booking.statuses[status],
      cancel_reason: status == :cancelled ? 'Pelanggan membatalkan' : nil, scheduled_at: scheduled_at, created_at: created_at,
      updated_at: created_at }
  end

  # The agent of the Q&A tab (#337) and, with no products, the other agent of the agent-switch race.
  def seed_qa_agent
    agent = AiAgent.create!(account: @account, name: 'QA Bench')
    rows = (1..QA).map do |n|
      { account_id: @account.id, ai_agent_id: agent.id, source_type: AiAgent::KnowledgeSource.source_types[:qa],
        status: AiAgent::KnowledgeSource.statuses[:ready], title: "Pertanyaan #{n}: #{words(7)}?", content: "#{words(60).capitalize}.",
        metadata: {}, created_at: now, updated_at: now }
    end
    AiAgent::KnowledgeSource.insert_all!(rows)
  end

  def words(count)
    Array.new(count) { pick(QA_WORDS) }.join(' ')
  end

  def counts
    { accounts: Account.count, users: User.count, inboxes: Inbox.count, contacts: Contact.count,
      conversations: Conversation.group(:status).count, messages: Message.unscope(:order).count, ai_agents: AiAgent.count,
      products: AiAgent::Product.group(:product_type).count, product_categories: AiAgent::ProductOption.count,
      bookings: Booking.group(:status).count, qa: AiAgent::KnowledgeSource.qa.count }
  end
end
# rubocop:enable Rails/SkipsModelValidations

NavbenchSeed.new(ENV.fetch('NAVBENCH_ADMIN_PASSWORD')).perform

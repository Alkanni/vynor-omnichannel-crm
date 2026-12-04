require 'rails_helper'

RSpec.describe AiAgent do
  let(:account) { create(:account) }
  let(:ai_agent) { build(:ai_agent, account: account) }

  describe 'defaults' do
    it 'uses the assistant default model and the documented settings' do
      expect(ai_agent).to have_attributes(
        model: Llm::Models.default_model_for('assistant'),
        stop_ai_after_handoff: true, silent_handoff: false, history_limit: 30, read_file_limit: 3,
        context_limit: 8, context_expansion_radius: 0, temperature: 'balanced', message_await: 10, message_limit: 10,
        watcher_enabled: false, timezone: 'Asia/Jakarta', session_only_memory: false,
        ignore_team_handoff: false, allowed_label_ids: [], scope_mode: 'off', scope_policy_version: 0, web_search_enabled: false,
        web_search_domains: nil, promotion_offers_enabled: false
      )
      expect(ai_agent).to be_valid
    end
  end

  describe 'validations' do
    it 'requires a name' do
      ai_agent.name = ''
      expect(ai_agent).not_to be_valid
    end

    it 'enforces text length limits' do
      ai_agent.assign_attributes(
        behavior: 'a' * 15_001, welcome_message: 'a' * 5_001, transfer_conditions: 'a' * 3_001,
        label_conditions: 'a' * 3_001, pending_assigned_message: 'a' * 201, pending_unassigned_message: 'a' * 201,
        business_description: 'a' * 3_001, allowed_topics: 'a' * 3_001, disallowed_topics: 'a' * 3_001
      )

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(
        :behavior, :welcome_message, :transfer_conditions, :label_conditions,
        :pending_assigned_message, :pending_unassigned_message,
        :business_description, :allowed_topics, :disallowed_topics
      )
    end

    it 'accepts text at the length limits' do
      ai_agent.assign_attributes(behavior: 'a' * 15_000, welcome_message: 'a' * 5_000, pending_assigned_message: 'a' * 200)
      expect(ai_agent).to be_valid
    end

    it 'enforces numeric ranges' do
      ai_agent.assign_attributes(history_limit: 0, read_file_limit: 11, context_limit: 101, context_expansion_radius: 4, message_await: -1,
                                 message_limit: 1001)

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(
        :history_limit, :read_file_limit, :context_limit, :context_expansion_radius, :message_await, :message_limit
      )
    end

    it 'rejects unknown temperature, timezone, and scope mode values' do
      ai_agent.assign_attributes(temperature: 'wild', timezone: 'Mars/Olympus', scope_mode: 'loose')

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(:temperature, :timezone, :scope_mode)
    end

    it 'requires a business description, allowed topics, and the three scope replies in strict mode only' do
      ai_agent.assign_attributes(scope_mode: 'strict', business_description: "  \n", allowed_topics: '', off_topic_message: ' ')

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names)
        .to contain_exactly(:business_description, :allowed_topics, :off_topic_message, :clarification_message, :knowledge_gap_message)

      ai_agent.assign_attributes(business_description: 'Toko roti', allowed_topics: 'Harga', off_topic_message: 'Maaf, di luar layanan kami.',
                                 clarification_message: 'Produk yang mana, Kak?', knowledge_gap_message: 'Maaf, info itu belum ada.')
      expect(ai_agent).to be_valid

      ai_agent.assign_attributes(scope_mode: 'off', business_description: nil, allowed_topics: nil, off_topic_message: nil,
                                 clarification_message: nil, knowledge_gap_message: nil)
      expect(ai_agent).to be_valid
    end

    it 'limits the scope replies to 1,000 characters' do
      ai_agent.assign_attributes(off_topic_message: 'a' * 1_001, clarification_message: 'a' * 1_000, knowledge_gap_message: 'a' * 1_001)

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(:off_topic_message, :knowledge_gap_message)
    end

    it 'allows web search in strict mode only' do
      ai_agent.web_search_enabled = true

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.full_messages).to eq(['Web search enabled needs the Strict scope mode'])

      ai_agent.assign_attributes(scope_mode: 'strict', business_description: 'Bengkel mobil', allowed_topics: 'Servis', off_topic_message: 'Maaf.',
                                 clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.')
      expect(ai_agent).to be_valid
    end

    it 'allows proactive promotion offers in strict mode only' do
      ai_agent.promotion_offers_enabled = true

      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.full_messages).to eq(['Promotion offers enabled needs the Strict scope mode'])

      ai_agent.assign_attributes(scope_mode: 'strict', business_description: 'Bengkel mobil', allowed_topics: 'Servis', off_topic_message: 'Maaf.',
                                 clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.')
      expect(ai_agent).to be_valid
    end

    it 'accepts web search domains as host names separated by commas, spaces, or line breaks' do
      ai_agent.web_search_domains = "kompas.com, otomotif.tempo.co\nOTO.com  auto2000.co.id"
      expect(ai_agent).to be_valid
      expect(ai_agent.web_search_domain_list).to eq(%w[kompas.com otomotif.tempo.co OTO.com auto2000.co.id])

      ['https://kompas.com', 'kompas.com/otomotif', 'kompas', '-kompas.com', 'kompas .com', "#{'a' * 997}.com"].each do |domains|
        ai_agent.web_search_domains = domains
        expect(ai_agent).not_to be_valid, domains
        expect(ai_agent.errors.attribute_names).to eq([:web_search_domains])
      end
    end

    it 'rejects models outside the assistant feature' do
      ai_agent.model = 'whisper-1'
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to eq([:model])
    end

    it 'rejects coming soon models' do
      ai_agent.model = 'claude-sonnet-4.5'
      expect(ai_agent).not_to be_valid
    end

    context 'when gateway models are configured' do
      before { create(:installation_config, name: 'AI_AGENT_MODELS', value: ' cx/gpt-5.5, cx/gpt-5.4-mini,,cx/gpt-5.5 ') }

      it 'accepts only those models and defaults new agents to the first one' do
        expect(described_class.new.model).to eq('cx/gpt-5.5')
        expect(described_class.available_models).to eq([{ id: 'cx/gpt-5.5', display_name: 'cx/gpt-5.5' },
                                                        { id: 'cx/gpt-5.4-mini', display_name: 'cx/gpt-5.4-mini' }])

        ai_agent.model = 'cx/gpt-5.4-mini'
        expect(ai_agent).to be_valid
        ai_agent.model = 'gpt-4.1'
        expect(ai_agent).not_to be_valid
      end
    end

    it 'accepts labels of the same account only' do
      own_label = create(:label, account: account)
      other_label = create(:label)

      ai_agent.allowed_label_ids = [own_label.id]
      expect(ai_agent).to be_valid

      ai_agent.allowed_label_ids = [own_label.id, other_label.id]
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to eq([:allowed_label_ids])
    end

    it 'rejects non integer label ids' do
      ai_agent.allowed_label_ids = ['1']
      expect(ai_agent).not_to be_valid
    end

    it 'requires a condition and a label of the same account while bookings are on' do
      ai_agent.booking_enabled = true
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(:booking_conditions, :booking_label_id)

      ai_agent.assign_attributes(booking_conditions: 'Saat customer ingin datang ke bengkel.', booking_label_id: create(:label).id)
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to eq([:booking_label_id])

      ai_agent.booking_label_id = create(:label, account: account).id
      expect(ai_agent).to be_valid
    end

    it 'takes booking conditions of up to 3,000 characters' do
      ai_agent.booking_conditions = 'a' * 3_000
      expect(ai_agent).to be_valid

      ai_agent.booking_conditions = 'a' * 3_001
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to eq([:booking_conditions])
    end

    it 'takes a booking summary template of up to 5,000 characters that is a Liquid template' do
      ai_agent.booking_summary_template = "Ringkasan {{booking.service}}\n#{'a' * 4_950}"
      expect(ai_agent).to be_valid

      ai_agent.booking_summary_template = 'Ringkasan {{booking.service'
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.full_messages).to eq(
        ['Booking summary template has a variable or tag that is not closed, such as {{booking.service']
      )

      ai_agent.booking_summary_template = 'a' * 5_001
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to eq([:booking_summary_template])
    end

    it 'takes booking messages of up to 5,000 characters that are Liquid templates' do
      ai_agent.assign_attributes(booking_confirmed_message: "Halo {{booking.customer_name}}, #{'a' * 4_950}", booking_cancelled_message: '')
      expect(ai_agent).to be_valid

      ai_agent.assign_attributes(booking_confirmed_message: 'a' * 5_001, booking_cancelled_message: 'Booking {{booking.service dibatalkan')
      expect(ai_agent).not_to be_valid
      expect(ai_agent.errors.attribute_names).to contain_exactly(:booking_confirmed_message, :booking_cancelled_message)
      expect(ai_agent.errors.full_messages).to include(
        'Booking cancelled message has a variable or tag that is not closed, such as {{booking.service'
      )
    end

    it 'accepts up to ten booking fields with trimmed names that are unique and not core field names' do
      text = { 'name' => 'Plat nomor', 'description' => '', 'type' => 'text', 'options' => [], 'required' => false }
      ai_agent.booking_fields = [text, text.merge('name' => 'Jumlah orang', 'type' => 'number', 'description' => 'a' * 200, 'required' => true),
                                 text.merge('name' => 'Mobil', 'type' => 'choice', 'options' => Array.new(20) { |index| "Mobil #{index}" })]
      expect(ai_agent).to be_valid

      names = [Array.new(11) { |index| "Field #{index}" }, %w[Plat plat], ['Service'], [' Plat'], [''], ['a' * 51], ["Plat\nnomor"], [1]]
      names.each do |list|
        ai_agent.booking_fields = list.map { |name| text.merge('name' => name) }
        expect(ai_agent).not_to be_valid, list.inspect
      end
    end

    it 'accepts only booking fields with the keys of a field, a type, a short description, and options for a choice alone' do
      text = { 'name' => 'Plat nomor', 'description' => '', 'type' => 'text', 'options' => [], 'required' => false }
      choice = text.merge('type' => 'choice', 'options' => %w[Mobil Motor])

      [['Plat nomor'], text, [text.merge('placeholder' => '')], [text.except('options')], [text.merge('type' => 'date')],
       [text.merge('description' => 'a' * 201)], [text.merge('description' => nil)], [text.merge('required' => 'true')],
       [text.merge('options' => %w[Mobil Motor])], [text.merge('type' => 'number', 'options' => ['1'])],
       [choice.merge('options' => ['Mobil'])], [choice.merge('options' => Array.new(21) { |index| "Opsi #{index}" })],
       [choice.merge('options' => %w[Mobil mobil])], [choice.merge('options' => ['Mobil', ' '])], [choice.merge('options' => 'Mobil, Motor')],
       [choice.merge('options' => ['Mobil', 'a' * 51])]].each do |fields|
        ai_agent.booking_fields = fields
        expect(ai_agent).not_to be_valid, fields.inspect
        expect(ai_agent.errors.attribute_names).to eq([:booking_fields])
      end
    end

    it 'accepts up to 30 booking services with trimmed names of up to 100 characters that are unique' do
      ai_agent.booking_services = Array.new(29) { |index| "Layanan #{index}" } + ['a' * 100]
      expect(ai_agent).to be_valid

      [Array.new(31) { |index| "Layanan #{index}" }, ['Ganti oli', 'ganti oli'], [' Ganti oli'], [''], ['a' * 101], ["Ganti\noli"], [1],
       'Ganti oli'].each do |services|
        ai_agent.booking_services = services
        expect(ai_agent).not_to be_valid, services.inspect
        expect(ai_agent.errors.attribute_names).to eq([:booking_services])
      end
    end
  end

  describe '#booking?' do
    let(:ai_agent) do
      build(:ai_agent, account: account, booking_enabled: true, booking_conditions: 'Saat customer ingin booking.',
                       booking_label_id: create(:label, account: account).id)
    end

    it 'is on for an agent that turned it on while its account has the bookings feature' do
      expect(ai_agent.booking?).to be(false)

      account.enable_features!('bookings')
      expect(ai_agent.booking?).to be(true)

      ai_agent.booking_enabled = false
      expect(ai_agent.booking?).to be(false)
    end
  end

  describe '#web_search?' do
    let(:ai_agent) do
      build(:ai_agent, account: account, scope_mode: 'strict', business_description: 'Bengkel mobil', allowed_topics: 'Servis',
                       off_topic_message: 'Maaf.', clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.',
                       web_search_enabled: true)
    end

    it 'is on for an agent that turned it on while the web search API key is set' do
      expect(ai_agent.web_search?).to be(false)

      create(:installation_config, name: 'AI_AGENT_WEB_SEARCH_API_KEY', value: 'exa-test-key')
      expect(ai_agent.web_search?).to be(true)

      ai_agent.web_search_enabled = false
      expect(ai_agent.web_search?).to be(false)
    end
  end

  describe '#knowledge_stats' do
    it 'counts characters of every manual knowledge source' do
      ai_agent.save!
      create(:ai_agent_knowledge_source, ai_agent: ai_agent, content: 'a' * 10)
      create(:ai_agent_knowledge_source, ai_agent: ai_agent, content: nil)
      create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent, title: 'q' * 3, content: 'a' * 4)
      create(:ai_agent_product, ai_agent: ai_agent, name: 'n' * 5, description: 'd' * 6)

      create(:ai_agent_knowledge_source, ai_agent: ai_agent, source_type: :website, external_url: 'https://grandsehat.example.com',
                                         content: 'w' * 8)

      expect(ai_agent.knowledge_stats).to eq(
        files: 0, links: 1, text_characters: 10, qa_count: 1, qa_characters: 7, products: 1, promotions: 0, total_characters: 36
      )
    end

    it 'counts the promotions active today in the timezone of the agent' do
      ai_agent.update!(timezone: 'Asia/Jakarta')
      travel_to(Time.utc(2026, 11, 25, 17, 0))
      create(:ai_agent_promotion, ai_agent: ai_agent)
      create(:ai_agent_promotion, ai_agent: ai_agent, starts_on: Date.new(2026, 11, 26))
      create(:ai_agent_promotion, ai_agent: ai_agent, ends_on: Date.new(2026, 11, 25))

      expect(ai_agent.knowledge_stats[:promotions]).to eq(2)
    end

    it 'counts simple and variable products, not their variants' do
      ai_agent.save!
      create(:ai_agent_product, ai_agent: ai_agent)
      create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: %w[1L 4L])

      expect(ai_agent.knowledge_stats[:products]).to eq(2)
    end

    it 'counts active products only, and their characters (#238)' do
      ai_agent.save!
      create(:ai_agent_product, ai_agent: ai_agent, name: 'n' * 5, description: 'd' * 6)
      AiAgents::Catalog::Lifecycle.new(create(:ai_agent_product, ai_agent: ai_agent, name: 'a' * 7, description: nil)).archive!

      expect(ai_agent.knowledge_stats).to include(products: 1, total_characters: 11)
    end
  end

  describe 'scope policy version' do
    before { ai_agent.save! }

    it 'goes up by one when a policy attribute changes' do
      { business_description: 'Toko roti', allowed_topics: 'Harga', disallowed_topics: 'Politik', off_topic_message: 'Maaf.',
        clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.', scope_mode: 'strict', web_search_enabled: true,
        web_search_domains: 'kompas.com' }.each do |attribute, value|
        expect { ai_agent.update!(attribute => value) }.to change(ai_agent, :scope_policy_version).by(1)
      end
    end

    it 'goes up once when a save changes several policy attributes' do
      expect do
        ai_agent.update!(scope_mode: 'strict', business_description: 'Toko roti', allowed_topics: 'Harga', off_topic_message: 'Maaf.',
                         clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.')
      end.to change(ai_agent, :scope_policy_version).by(1)
    end

    it 'stays when other settings change' do
      expect { ai_agent.update!(behavior: 'Jawab singkat.', message_limit: 20) }.not_to change(ai_agent, :scope_policy_version)
    end

    it 'stays when the settings form sends unset or padded policy fields' do
      ai_agent.update!(business_description: 'Toko roti')

      expect do
        ai_agent.update!(business_description: " Toko roti\n", allowed_topics: '', disallowed_topics: ' ', off_topic_message: '',
                         clarification_message: "\n", knowledge_gap_message: ' ', web_search_domains: ' ', name: 'Baru')
      end.not_to change(ai_agent, :scope_policy_version)
      expect(ai_agent.reload).to have_attributes(business_description: 'Toko roti', allowed_topics: nil, disallowed_topics: nil,
                                                 off_topic_message: nil, clarification_message: nil, knowledge_gap_message: nil,
                                                 web_search_domains: nil)
    end
  end

  describe '#duplicate!' do
    it 'copies knowledge sources, product options, and products with their SKUs, fields, options, and images' do
      ai_agent.save!
      create(:ai_agent_knowledge_source, ai_agent: ai_agent, title: 'Default', content: 'Sejarah Grand Sehat')
      create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
      brand = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
      unit = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
      create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'category', name: 'Oli')
      product = build(:ai_agent_product, ai_agent: ai_agent, name: 'Balance arm', sku: 'BAL-1', brand: brand, price_unit: unit,
                                         price_type: 'starting_from', bonus: 'Gratis pasang')
      product.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
      product.save!
      create(:ai_agent_product, ai_agent: ai_agent, name: 'Konsultasi', price: nil, price_type: 'contact_for_price', stock: nil)

      copy = ai_agent.duplicate!

      expect(copy.knowledge_sources.pluck(:source_type, :title)).to match_array(ai_agent.knowledge_sources.pluck(:source_type, :title))
      # The copies are made in the order the database returns the records, which is not fixed.
      expect(copy.product_options.pluck(:kind, :name)).to contain_exactly(%w[brand Shell], %w[price_unit Liter], %w[category Oli])
      fields = %i[sku product_type name description price price_type stock bonus]
      expect(copy.products.pluck(*fields)).to match_array(ai_agent.products.pluck(*fields))
      options = copy.product_options.index_by(&:name)
      expect(copy.products.find_by!(sku: 'BAL-1')).to have_attributes(brand: options['Shell'], category: nil, price_unit: options['Liter'])
      copied_image = copy.products.find_by!(sku: 'BAL-1').image
      expect(copied_image).to be_attached
      expect(copied_image.blob_id).not_to eq(product.image.blob_id)
    end

    it 'copies promotions with their period, linked to the copies of their products' do
      ai_agent.save!
      products = create_list(:ai_agent_product, 2, ai_agent: ai_agent)
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon', starts_on: Date.new(2026, 11, 1), ends_on: Date.new(2026, 11, 30),
                                  products: products)
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Gratis cuci')

      copy = ai_agent.duplicate!

      expect(copy.promotions.order(:id).pluck(:title, :description, :starts_on, :ends_on))
        .to eq(ai_agent.promotions.order(:id).pluck(:title, :description, :starts_on, :ends_on))
      expect(copy.promotions.find_by(title: 'Diskon').products).to match_array(copy.products)
      expect(copy.promotions.find_by(title: 'Gratis cuci').products).to be_empty
      expect(ai_agent.promotions.find_by(title: 'Diskon').products).to match_array(products)
    end

    it 'copies variable products with their variants, and the promotions of a variable product to its copy' do
      ai_agent.save!
      unit = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
      variable = create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'HX', name: 'Helix', variant_names: ['1L'])
      variable.add_variant!(sku: 'HX-4L', variant_name: '4L', price: 550_000, price_type: 'starting_from', price_unit: unit, stock: 0,
                            bonus: 'Gratis')
      create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon', products: [variable])

      copy = ai_agent.duplicate!

      copied = copy.products.variable.sole
      expect(copied).to have_attributes(sku: 'HX', name: 'Helix', description: variable.description, price: nil)
      fields = %i[sku variant_name price price_type stock bonus]
      expect(copied.variants.pluck(*fields)).to eq(variable.variants.pluck(*fields))
      expect(copied.variants.second.price_unit).to eq(copy.product_options.sole)
      expect(copied.variants).to all(have_attributes(ai_agent: copy, parent: copied))
      expect(copy.promotions.sole.products).to eq([copied])
      expect(variable.reload.variants.count).to eq(2)
    end

    it 'copies archived products and variants as archived, with a promotion still linked to its archived product (#238)' do
      ai_agent.save!
      variable = create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'HX', variant_names: %w[1L 4L])
      AiAgents::Catalog::Lifecycle.new(variable.variants.second).archive!
      variable.add_variant!(sku: 'HX-4L-NEW', variant_name: '4L', price: 560_000)
      simple = create(:ai_agent_product, ai_agent: ai_agent, sku: 'STB')
      AiAgents::Catalog::Lifecycle.new(simple).archive!
      create(:ai_agent_promotion, ai_agent: ai_agent, products: [simple])

      copy = ai_agent.duplicate!

      copied = copy.products.variable.sole
      expect(copied.variants.map { |variant| [variant.variant_name, variant.archived_at?] }).to eq([['1L', false], ['4L', true], ['4L', false]])
      expect(copy.products.find_by!(sku: 'STB').archived_at).to be_present
      expect(copy.promotions.sole.products.pluck(:sku)).to eq(['STB'])
    end

    it 'starts the copy untrained, without the indexing error of the original' do
      ai_agent.update!(trained_at: 1.day.ago, training_error: 'The AI model request failed (TimeoutError)', training_failed_at: 1.hour.ago)

      expect(ai_agent.duplicate!).to have_attributes(trained_at: nil, training_error: nil, training_failed_at: nil)
    end

    it 'copies the settings under a new name' do
      label = create(:label, account: account)
      ai_agent.update!(welcome_message: 'Halo', allowed_label_ids: [label.id], history_limit: 12, context_expansion_radius: 2,
                       temperature: 'creative', scope_mode: 'strict',
                       business_description: 'Toko roti', allowed_topics: 'Harga', disallowed_topics: 'Politik', off_topic_message: 'Maaf.',
                       clarification_message: 'Yang mana?', knowledge_gap_message: 'Belum ada info.')

      copy = ai_agent.duplicate!

      expect(copy).to be_persisted
      expect(copy.id).not_to eq(ai_agent.id)
      expect(copy.name).to eq("#{ai_agent.name} (Copy)")
      expect(copy.attributes.except('id', 'name', 'created_at', 'updated_at'))
        .to eq(ai_agent.attributes.except('id', 'name', 'created_at', 'updated_at'))
    end

    it 'does not copy the inbox connections or the training time' do
      ai_agent.update!(trained_at: Time.current)
      create(:ai_agent_inbox, ai_agent: ai_agent)

      copy = ai_agent.duplicate!

      expect(copy.inboxes).to be_empty
      expect(copy.trained_at).to be_nil
    end
  end

  it 'deletes its variable products with their variants, in whatever order the database returns them' do
    ai_agent.save!
    variable = create(:ai_agent_variable_product, ai_agent: ai_agent, variant_names: %w[1L 4L])
    variable.update!(name: 'Helix Pro')

    expect { ai_agent.destroy! }.to change(AiAgent::Product, :count).by(-3)
  end

  describe '#schedule_training' do
    before do
      ai_agent.save!
      Redis::Alfred.delete(format(Redis::Alfred::AI_AGENT_TRAINING_SCHEDULED, id: ai_agent.id))
    end

    after { Redis::Alfred.delete(format(Redis::Alfred::AI_AGENT_TRAINING_SCHEDULED, id: ai_agent.id)) }

    it 'queues one indexing job for a burst of knowledge changes' do
      expect do
        create(:ai_agent_knowledge_source, ai_agent: ai_agent)
        create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
        create(:ai_agent_product, ai_agent: ai_agent)
      end.to have_enqueued_job(AiAgents::IndexKnowledgeJob).with(ai_agent).exactly(:once)
    end
  end
end

require 'rails_helper'

RSpec.describe Vynor::Preset do
  let(:account) { create(:account) }
  let(:new_account) { create(:account) }
  let(:dir) { Rails.root.join('tmp', "vynor-preset-spec-#{SecureRandom.hex(4)}") }
  let(:booking_label) { create(:label, account: account, title: 'booking', color: '#123456', description: 'Booking masuk') }
  let(:vip_label) { create(:label, account: account, title: 'vip') }
  let(:ai_agent) do
    create(:ai_agent, account: account, model: 'cx/gpt-6-luna', behavior: "Kamu CS Grand Sehat.\nJawab singkat.", scope_mode: 'strict',
                      business_description: 'Bengkel dan cuci mobil', allowed_topics: 'Layanan bengkel', off_topic_message: 'Maaf.',
                      clarification_message: 'Maksudnya?', knowledge_gap_message: 'Belum ada info.', booking_enabled: true,
                      booking_conditions: 'Buka 08.00-17.00', booking_label_id: booking_label.id, allowed_label_ids: [vip_label.id],
                      context_limit: 15)
  end

  before do
    InstallationConfig.where(name: 'AI_AGENT_MODELS').first_or_initialize.update!(value: 'cx/gpt-6-luna')
    InstallationConfig.where(name: 'AI_AGENT_PRODUCT_CURRENCY').first_or_initialize.update!(value: 'IDR')
    InstallationConfig.where(name: 'CAPTAIN_OPEN_AI_API_KEY').first_or_initialize.update!(value: 'sk-preset-spec-secret')
    account.update!(settings: { 'auto_resolve_after' => 1440, 'auto_resolve_label' => 'booking' })
    account.enable_features!('bookings')
    create(:canned_response, account: account, short_code: 'jam', content: 'Buka setiap hari.')

    create(:ai_agent_knowledge_source, ai_agent: ai_agent, title: 'Profil', content: 'Grand Sehat berdiri sejak 2010.')
    create(:ai_agent_knowledge_source, :qa, ai_agent: ai_agent)
    file_source = ai_agent.knowledge_sources.new(source_type: :file, content: '# Harga cuci mobil Rp50.000')
    file_source.file.attach(io: StringIO.new('# Harga cuci mobil Rp50.000'), filename: 'harga.md', content_type: 'text/markdown')
    file_source.save!

    brand = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'brand', name: 'Shell')
    unit = create(:ai_agent_product_option, ai_agent: ai_agent, kind: 'price_unit', name: 'Liter')
    product = build(:ai_agent_product, ai_agent: ai_agent, sku: 'TUNE-1', name: 'Tune up', brand: brand, price_type: 'starting_from')
    product.image.attach(io: Rails.root.join('spec/assets/avatar.png').open, filename: 'avatar.png', content_type: 'image/png')
    product.save!
    variable = create(:ai_agent_variable_product, ai_agent: ai_agent, sku: 'HX', name: 'Helix', variant_names: ['1L'])
    variable.add_variant!(sku: 'HX-4L', variant_name: '4L', price: 550_000, price_unit: unit, stock: 0)
    create(:ai_agent_product, ai_agent: ai_agent, sku: 'OLD-1', archived_at: 1.day.ago)
    create(:ai_agent_promotion, ai_agent: ai_agent, title: 'Diskon', starts_on: Date.new(2026, 12, 1), ends_on: Date.new(2026, 12, 31),
                                products: [product, variable])
  end

  after { FileUtils.rm_rf(dir) }

  context 'when the export of an account is imported into another account' do
    let(:copy) { new_account.ai_agents.sole }

    before do
      described_class::Exporter.new(account: account, ai_agents: [ai_agent], dir: dir).perform
      InstallationConfig.find_by!(name: 'AI_AGENT_PRODUCT_CURRENCY').update!(value: 'USD')
      described_class::Importer.new(account: new_account, dir: dir).perform
    end

    it 'writes no secret to the preset' do
      contents = Dir.glob(dir.join('**/*')).select { |path| File.file?(path) }.map { |path| File.binread(path) }.join

      expect(contents).to include('IDR')
      expect(contents).not_to include('sk-preset-spec-secret')
    end

    it 'restores the Captain settings, account settings and features, labels, and canned responses' do
      expect(InstallationConfig.find_by!(name: 'AI_AGENT_PRODUCT_CURRENCY').value).to eq('IDR')
      expect(new_account.reload.enabled_features.keys).to match_array(account.enabled_features.keys)
      expect(new_account.settings).to include('auto_resolve_after' => 1440, 'auto_resolve_label' => 'booking')
      expect(new_account.labels.pluck(:title, :color, :description))
        .to contain_exactly(['booking', '#123456', 'Booking masuk'], ['vip', vip_label.color, nil])
      expect(new_account.canned_responses.pluck(:short_code, :content)).to eq([['jam', 'Buka setiap hari.']])
    end

    it 'copies the AI Agent settings, with its labels matched by title' do
      excluded = described_class::AGENT_EXCLUDED_ATTRIBUTES

      expect(copy.attributes.except(*excluded)).to eq(ai_agent.reload.attributes.except(*excluded))
      expect(copy.booking_label_id).to eq(new_account.labels.find_by!(title: 'booking').id)
      expect(copy.allowed_label_ids).to eq([new_account.labels.find_by!(title: 'vip').id])
    end

    it 'copies the knowledge sources with their files' do
      fields = AiAgent::KnowledgeSource::COPIED_FIELDS
      copied_file = copy.knowledge_sources.file.sole.file

      expect(copy.knowledge_sources.order(:id).pluck(*fields)).to eq(ai_agent.knowledge_sources.order(:id).pluck(*fields))
      expect([copied_file.filename.to_s, copied_file.download]).to eq(['harga.md', '# Harga cuci mobil Rp50.000'])
    end

    it 'copies the product options and the products with their variants, options, images, and archive time' do
      fields = AiAgent::Product::COPIED_FIELDS - ['archived_at']
      options = copy.product_options.index_by(&:name)

      expect(copy.product_options.pluck(:kind, :name)).to contain_exactly(%w[brand Shell], %w[price_unit Liter])
      expect(copy.products.order(:sku).pluck(*fields)).to eq(ai_agent.products.order(:sku).pluck(*fields))
      expect(copy.products.find_by!(sku: 'OLD-1').archived_at).to be_within(1.second).of(ai_agent.products.find_by!(sku: 'OLD-1').archived_at)
      expect(copy.products.find_by!(sku: 'TUNE-1')).to have_attributes(brand: options['Shell'])
      expect(copy.products.find_by!(sku: 'TUNE-1').image.download).to eq(Rails.root.join('spec/assets/avatar.png').binread)
      expect(copy.products.find_by!(sku: 'HX-4L')).to have_attributes(parent: copy.products.find_by!(sku: 'HX'), price_unit: options['Liter'])
    end

    it 'copies the promotions with their period, linked to the products by SKU' do
      expect(copy.promotions.sole).to have_attributes(title: 'Diskon', starts_on: Date.new(2026, 12, 1), ends_on: Date.new(2026, 12, 31))
      expect(copy.promotions.sole.products.pluck(:sku)).to contain_exactly('TUNE-1', 'HX')
    end

    it 'refuses a second import into the same account without writing anything' do
      counts = -> { [new_account.ai_agents.count, AiAgent::KnowledgeSource.count, AiAgent::Product.count, Label.count] }
      before_counts = counts.call

      expect { described_class::Importer.new(account: new_account, dir: dir).perform }
        .to(raise_error { |error| expect(error.class.name).to eq('Vynor::Preset::Error') })
      expect(counts.call).to eq(before_counts)
    end
  end
end

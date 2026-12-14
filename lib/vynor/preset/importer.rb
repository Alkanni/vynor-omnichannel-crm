# Loads a preset written by Vynor::Preset::Exporter into an account, normally the one the onboarding of a new install made.
# Everything is written in one transaction, and an account that already has an AI Agent named like one of the preset is refused.
# The imported knowledge is indexed by the usual training job once the transaction commits.
class Vynor::Preset::Importer
  def initialize(account:, dir:)
    @account = account
    @dir = Pathname(dir)
  end

  def perform
    manifest = read(Vynor::Preset::MANIFEST)
    agents = manifest['agents'].index_with { |slug| read("agents/#{slug}/agent.yml") }
    taken = @account.ai_agents.where(name: agents.values.pluck('name')).pluck(:name)
    raise Vynor::Preset::Error, "Account #{@account.id} already has the AI Agents #{taken.to_sentence}" if taken.any?

    ActiveRecord::Base.transaction do
      import_installation_configs(manifest['installation_configs'])
      import_labels(manifest['labels'])
      import_account(manifest['account'])
      import_canned_responses(manifest['canned_responses'])
      agents.each { |slug, attributes| import_agent(slug, attributes) }
    end
  end

  private

  # The same write as Super Admin → Settings (see SuperAdmin::AppConfigsController#create).
  def import_installation_configs(configs)
    configs.each do |name, value|
      InstallationConfig.where(name: name).first_or_initialize(locked: false).update!(value: value)
    end
  end

  def import_labels(labels)
    labels.each { |label| @account.labels.find_or_initialize_by(title: label['title']).update!(label) }
  end

  def import_canned_responses(responses)
    responses.each { |response| @account.canned_responses.find_or_initialize_by(short_code: response['short_code']).update!(response) }
  end

  def import_account(attributes)
    @account.assign_attributes(attributes.slice('locale', 'auto_resolve_duration'))
    @account.settings = @account.settings.merge(attributes['settings'])
    @account.enable_features(*attributes['features'])
    @account.disable_features(*(@account.all_features.keys - attributes['features']))
    @account.save!
  end

  def import_agent(slug, attributes)
    ai_agent = @account.ai_agents.create!(
      attributes.except('booking_label', 'allowed_labels').merge(
        'booking_label_id' => attributes['booking_label'] && @account.labels.find_by!(title: attributes['booking_label']).id,
        'allowed_label_ids' => @account.labels.where(title: attributes['allowed_labels']).ids
      )
    )
    read("agents/#{slug}/knowledge.yml").each do |entry|
      source = ai_agent.knowledge_sources.new(entry.except('file'))
      attach(source.file, slug, entry['file']) if entry['file']
      source.save!
    end
    import_catalog(ai_agent, slug, read("agents/#{slug}/catalog.yml"))
  end

  # Mirrors AiAgent#duplicate!: options first, then products with their variants, then promotions linked by SKU.
  def import_catalog(ai_agent, slug, catalog)
    options = catalog['product_options'].to_h { |option| [option.values_at('kind', 'name'), ai_agent.product_options.create!(option)] }
    catalog['products'].each do |entry|
      product = build_product(ai_agent, slug, entry, options)
      product.variants = entry.fetch('variants', []).map { |variant| build_product(ai_agent, slug, variant, options) }
      product.save!
    end
    products = ai_agent.products.reload.index_by(&:sku)
    catalog['promotions'].each do |entry|
      ai_agent.promotions.create!(entry.merge('products' => products.values_at(*entry['products'])))
    end
  end

  def build_product(ai_agent, slug, entry, options)
    product = ai_agent.products.new(entry.slice(*AiAgent::Product::COPIED_FIELDS))
    product.assign_attributes(brand: options[['brand', entry['brand']]], category: options[['category', entry['category']]],
                              price_unit: options[['price_unit', entry['price_unit']]])
    attach(product.image, slug, entry['image']) if entry['image']
    product
  end

  def attach(attachment, slug, file)
    attachment.attach(io: StringIO.new(@dir.join('agents', slug, file['path']).binread), filename: file['filename'],
                      content_type: file['content_type'])
  end

  def read(path)
    YAML.safe_load_file(@dir.join(path))
  end
end

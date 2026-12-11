# Writes the preset of an account and some of its AI Agents to an empty directory (see Vynor::Preset). It only reads.
class Vynor::Preset::Exporter
  def initialize(account:, ai_agents:, dir:)
    @account = account
    @ai_agents = ai_agents
    @dir = Pathname(dir)
  end

  def perform
    raise Vynor::Preset::Error, "#{@dir} is not empty" if @dir.exist? && @dir.children.any?

    @dir.mkpath
    write(Vynor::Preset::MANIFEST, manifest)
    @ai_agents.each { |ai_agent| export_agent(ai_agent) }
  end

  private

  def manifest
    {
      'installation_configs' => installation_configs,
      'account' => { 'locale' => @account.locale, 'auto_resolve_duration' => @account.auto_resolve_duration, 'settings' => @account.settings,
                     'features' => @account.enabled_features.keys },
      'labels' => @account.labels.map { |label| label.slice('title', 'description', 'color', 'show_on_sidebar') },
      'canned_responses' => @account.canned_responses.order(:id).map { |response| response.slice('short_code', 'content') },
      'agents' => @ai_agents.map { |ai_agent| ai_agent.name.parameterize }
    }
  end

  # The Captain tab without its secrets.
  def installation_configs
    secrets = ConfigLoader.new.general_configs.select { |config| config['type'] == 'secret' }.pluck('name')
    InstallationConfig.where(name: SuperAdmin::AppConfigsController::CAPTAIN_CONFIGS - secrets).reorder(:name)
                      .to_h { |config| [config.name, config.value] }
  end

  def export_agent(ai_agent)
    slug = ai_agent.name.parameterize
    # mkdir, not mkpath: two agents with the same slug fail here instead of overwriting each other.
    @dir.join('agents').mkpath
    @dir.join('agents', slug).mkdir
    write("agents/#{slug}/agent.yml", agent_attributes(ai_agent))
    write("agents/#{slug}/knowledge.yml", ai_agent.knowledge_sources.order(:id).map { |source| knowledge_entry(source, slug) })
    write("agents/#{slug}/catalog.yml", catalog(ai_agent, slug))
  end

  def agent_attributes(ai_agent)
    ai_agent.attributes.except(*Vynor::Preset::AGENT_EXCLUDED_ATTRIBUTES).merge(
      'booking_label' => ai_agent.booking_label_id && @account.labels.find(ai_agent.booking_label_id).title,
      'allowed_labels' => @account.labels.where(id: ai_agent.allowed_label_ids).pluck(:title)
    )
  end

  def knowledge_entry(source, slug)
    entry = source.slice(*AiAgent::KnowledgeSource::COPIED_FIELDS)
    entry['file'] = write_file(source.file, slug, "knowledge-#{source.id}") if source.file.attached?
    entry
  end

  def catalog(ai_agent, slug)
    {
      'product_options' => ai_agent.product_options.order(:id).map { |option| option.slice('kind', 'name') },
      'products' => ai_agent.products.not_variant.order(:id).map { |product| product_entry(product, slug) },
      'promotions' => ai_agent.promotions.order(:id).map do |promotion|
        promotion.slice('title', 'description', 'starts_on', 'ends_on').merge('products' => promotion.products.order(:id).pluck(:sku))
      end
    }
  end

  def product_entry(product, slug)
    entry = product.slice(*AiAgent::Product::COPIED_FIELDS)
                   .merge('brand' => product.brand&.name, 'category' => product.category&.name, 'price_unit' => product.price_unit&.name)
    entry['image'] = write_file(product.image, slug, "product-#{product.sku}") if product.image.attached?
    entry['variants'] = product.variants.order(:id).map { |variant| product_entry(variant, slug) } if product.variable?
    entry
  end

  def write_file(attachment, slug, prefix)
    path = "files/#{prefix}-#{attachment.filename.sanitized}"
    @dir.join('agents', slug, 'files').mkpath
    @dir.join('agents', slug, path).binwrite(attachment.download)
    { 'path' => path, 'filename' => attachment.filename.to_s, 'content_type' => attachment.content_type }
  end

  # as_json turns records' values (decimals, dates, times, indifferent hashes) into plain ones that YAML.safe_load reads back.
  def write(path, data)
    @dir.join(path).write(data.as_json.to_yaml)
  end
end

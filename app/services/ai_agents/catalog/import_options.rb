# The brands, categories, and price units of an AI agent as a product import names them (#240): by kind and by name
# regardless of case, as AiAgent::ProductOption keeps them unique. A name the agent does not have yet gives a new option,
# unsaved and the same one each time, which saving a product that uses it creates.
class AiAgents::Catalog::ImportOptions
  def initialize(ai_agent)
    @ai_agent = ai_agent
    # Read again each time, as a group sees the options the groups before it created.
    @by_id = AiAgent::ProductOption.where(ai_agent: ai_agent).index_by(&:id)
    @by_name = @by_id.values.index_by { |option| [option.kind, option.name.downcase] }
  end

  def [](kind, name)
    @by_name[[kind, name.downcase]] ||= AiAgent::ProductOption.new(ai_agent: @ai_agent, kind: kind, name: name)
  end

  def name_of(id)
    @by_id[id]&.name
  end
end

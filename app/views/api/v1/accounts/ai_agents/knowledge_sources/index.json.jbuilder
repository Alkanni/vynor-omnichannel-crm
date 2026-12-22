json.payload do
  json.array! @knowledge_sources do |knowledge_source|
    json.partial! 'api/v1/models/ai_agent_knowledge_source', formats: [:json], knowledge_source: knowledge_source,
                                                             index_summary: @index_summaries[knowledge_source.id]
  end
end
if @knowledge_sources.respond_to?(:total_count)
  json.meta do
    json.count @knowledge_sources.total_count
    json.current_page @knowledge_sources.current_page
  end
end

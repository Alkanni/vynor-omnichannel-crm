json.mode retrieval.mode
json.embedding_model retrieval.embedding_model
json.queries retrieval.queries
json.chunks retrieval.hits do |hit|
  source = hit.chunk.chunkable
  json.rank hit.rank
  json.score hit.score
  json.distance hit.chunk.try(:neighbor_distance)
  json.neighbor_of hit.neighbor_of
  json.content hit.chunk.content
  json.source do
    # The product list by category is rendered for the reply and has no source record (see AiAgents::CategoryListing).
    json.id source&.id
    if hit.categories
      json.type 'category'
      json.title hit.categories.map(&:name).join(', ')
    elsif source.is_a?(AiAgent::Product)
      json.type 'product'
      json.title source.name
    elsif source.is_a?(AiAgent::Promotion)
      json.type 'promotion'
      json.title source.title
    else
      json.type source.source_type
      json.title source.title
    end
  end
end

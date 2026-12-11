# The VYNOR preset: the settings, AI Agents, knowledge, and catalog of an account as plain files in the repository, so that a
# new install starts from them (see deploy/vynor/preset/README.md). Secrets and customer data never go in it.
#
# Layout of a preset directory:
#   preset.yml                    installation configs, account settings and features, labels, canned responses, agent list
#   agents/<slug>/agent.yml       the AI Agent's settings, with labels named by title
#   agents/<slug>/knowledge.yml   its knowledge sources
#   agents/<slug>/catalog.yml     its product options, products with their variants, and promotions with the SKUs they link
#   agents/<slug>/files/          the files of its file sources and the images of its products
module Vynor::Preset
  DEFAULT_DIR = Rails.root.join('deploy/vynor/preset/data')
  MANIFEST = 'preset.yml'.freeze
  # Ids, timestamps, and training state belong to one install; labels travel by title (see agent.yml).
  AGENT_EXCLUDED_ATTRIBUTES = %w[id account_id created_at updated_at trained_at training_error training_failed_at booking_label_id
                                 allowed_label_ids].freeze

  Error = Class.new(StandardError)
end

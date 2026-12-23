require 'rails_helper'

RSpec.describe 'API routes', type: :routing do
  # Routes left behind by removed overlays answered with ActionNotFound (#392).
  it 'points every API route at an action its controller defines' do
    missing = Rails.application.routes.routes.filter_map do |route|
      controller, action = route.defaults.values_at(:controller, :action)
      next unless action && controller&.start_with?('api/', 'public/api/', 'platform/api/')

      klass = "#{controller.camelize}Controller".safe_constantize
      "#{route.verb} #{route.path.spec} -> #{controller}##{action}" unless klass&.action_methods&.include?(action)
    end

    expect(missing).to be_empty
  end
end

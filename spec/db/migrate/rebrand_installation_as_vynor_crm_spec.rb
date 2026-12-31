require 'rails_helper'
require Rails.root.join('db/migrate/20261231000000_rebrand_installation_as_vynor_crm')

RSpec.describe RebrandInstallationAsVynorCrm do
  let(:migration) { described_class.new.tap { |migration| migration.verbose = false } }
  let(:names) { described_class::CHATWOOT_DEFAULTS.keys }

  before do
    InstallationConfig.where(name: names).delete_all
    described_class::CHATWOOT_DEFAULTS.each { |name, value| InstallationConfig.create!(name: name, value: value) }
    InstallationConfig.find_by!(name: 'BRAND_URL').update!(value: 'https://example.com')
  end

  it 'replaces only the values still at the Chatwoot defaults, and going down restores only the values still at the VYNOR defaults' do
    stored = -> { InstallationConfig.where(name: names).to_h { |config| [config.name, config.value] } }

    migration.migrate(:up)

    expect(stored.call).to eq(described_class::VYNOR_DEFAULTS.merge('BRAND_URL' => 'https://example.com'))

    InstallationConfig.find_by!(name: 'INSTALLATION_NAME').update!(value: 'Acme Support')
    migration.migrate(:down)

    expect(stored.call).to eq(described_class::CHATWOOT_DEFAULTS.merge('BRAND_URL' => 'https://example.com', 'INSTALLATION_NAME' => 'Acme Support'))
  end
end

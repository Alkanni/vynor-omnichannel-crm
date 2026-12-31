# Rebrands an existing installation as VYNOR CRM (#451). ConfigLoader never overwrites stored values, so only the values that
# still hold the old Chatwoot defaults change here, and a value an admin set by hand stays as it is.
class RebrandInstallationAsVynorCrm < ActiveRecord::Migration[8.1]
  CHATWOOT_DEFAULTS = {
    'INSTALLATION_NAME' => 'Chatwoot',
    'BRAND_NAME' => 'Chatwoot',
    'BRAND_URL' => 'https://www.chatwoot.com',
    'WIDGET_BRAND_URL' => 'https://www.chatwoot.com',
    'TERMS_URL' => 'https://www.chatwoot.com/terms-of-service',
    'PRIVACY_URL' => 'https://www.chatwoot.com/privacy-policy'
  }.freeze

  VYNOR_DEFAULTS = {
    'INSTALLATION_NAME' => 'VYNOR CRM',
    'BRAND_NAME' => 'VYNOR CRM',
    'BRAND_URL' => '',
    'WIDGET_BRAND_URL' => '',
    'TERMS_URL' => '',
    'PRIVACY_URL' => ''
  }.freeze

  def up
    replace_defaults(CHATWOOT_DEFAULTS, VYNOR_DEFAULTS)
  end

  def down
    replace_defaults(VYNOR_DEFAULTS, CHATWOOT_DEFAULTS)
  end

  private

  def replace_defaults(from, to)
    from.each do |name, value|
      config = InstallationConfig.find_by!(name: name)
      config.update!(value: to.fetch(name)) if config.value == value
    end
  end
end

namespace :vynor do
  namespace :preset do
    desc 'Write the VYNOR preset of an account (see Vynor::Preset). ACCOUNT_ID and AGENT_IDS (comma separated) are required; ' \
         'DIR defaults to deploy/vynor/preset/data and must be missing or empty. Only reads the database.'
    task export: :environment do
      account = Account.find(ENV.fetch('ACCOUNT_ID'))
      ai_agents = ENV.fetch('AGENT_IDS').split(',').map { |id| account.ai_agents.find(id) }
      dir = ENV.fetch('DIR', Vynor::Preset::DEFAULT_DIR)
      Vynor::Preset::Exporter.new(account: account, ai_agents: ai_agents, dir: dir).perform
      puts "Exported #{ai_agents.map(&:name).to_sentence} to #{dir}"
    end

    desc 'Load the VYNOR preset into an account, normally the one made by the onboarding of a new install. ACCOUNT_ID is ' \
         'required; DIR defaults to deploy/vynor/preset/data. Refuses an account that already has an AI Agent of the preset.'
    task import: :environment do
      account = Account.find(ENV.fetch('ACCOUNT_ID'))
      dir = ENV.fetch('DIR', Vynor::Preset::DEFAULT_DIR)
      Vynor::Preset::Importer.new(account: account, dir: dir).perform
      puts "Imported #{dir} into account #{account.id}; the AI Agents' knowledge is indexed in the background once the " \
           'Captain API keys are set (otherwise set them and press Train on each AI Agent).'
    end
  end
end

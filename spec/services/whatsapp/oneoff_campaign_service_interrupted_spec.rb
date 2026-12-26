require 'rails_helper'

# One-off WhatsApp campaigns whose run stops part way through the audience, as when the worker is stopped or one contact
# raises, and the run that continues them (#409, #411).
describe Whatsapp::OneoffCampaignService do
  let(:account) { create(:account).tap { |new_account| new_account.enable_features!(:whatsapp_campaign) } }
  let(:channel) { create(:channel_whatsapp, account: account, provider: 'whatsapp_cloud', validate_provider_config: false, sync_templates: false) }
  let(:label) { create(:label, account: account) }
  let!(:campaign) do
    create(:campaign, inbox: channel.inbox, account: account, message: 'Halo {{contact.name}}', audience: [{ type: 'Label', id: label.id }],
                      template_params: { 'name' => 'promo', 'namespace' => 'ns', 'category' => 'MARKETING', 'language' => 'id',
                                         'processed_params' => { 'body' => { 'name' => '{{contact.name}}' } } })
  end
  let!(:contacts) { create_list(:contact, 3, :with_phone_number, account: account).each { |contact| contact.update_labels([label.title]) } }
  let(:one_message_each) { contacts.to_h { |contact| [contact.id, 1] } }

  def campaign_messages_per_contact
    Message.where("messages.additional_attributes->>'campaign_id' = ?", campaign.id.to_s).joins(:conversation).pluck('conversations.contact_id').tally
  end

  # Makes the template rendering of the second contact raise once, as a run that stops there.
  def stop_at_second_contact
    renders = 0
    allow(Liquid::CampaignTemplateService).to receive(:new).and_wrap_original do |original, **arguments|
      renders += 1
      raise Errno::ECONNRESET, 'worker stopped' if renders == 2

      original.call(**arguments)
    end
  end

  it 'sends the template to every contact of the audience once and completes' do
    described_class.new(campaign: campaign).perform

    expect(campaign_messages_per_contact).to eq(one_message_each)
    expect(campaign.reload).to be_completed
  end

  it 'continues the rest of the audience when it runs again after stopping part way, without sending anyone twice' do
    stop_at_second_contact
    expect { described_class.new(campaign: campaign).perform }.to raise_error(Errno::ECONNRESET)
    expect(campaign.campaign_recipients.count).to eq(1)

    described_class.new(campaign: campaign.reload).perform

    expect(campaign_messages_per_contact).to eq(one_message_each)
    expect(campaign.campaign_recipients.count).to eq(3)
    expect(campaign.reload).to be_completed
  end

  it 'sends a recipient that an earlier run left without its message once' do
    left = campaign.campaign_recipients.create!(account: account, inbox: channel.inbox, contact: contacts.first)

    described_class.new(campaign: campaign).perform

    expect(campaign_messages_per_contact).to eq(one_message_each)
    expect(campaign.campaign_recipients.count).to eq(3)
    expect(left.reload.message_content).to eq("Halo #{contacts.first.name}")
  end

  it 'finishes the campaign when its trigger job runs again after a run stopped part way' do
    stop_at_second_contact
    expect { Campaigns::TriggerOneoffCampaignJob.perform_now(campaign) }.to raise_error(Errno::ECONNRESET)
    expect(campaign.reload).to be_processing

    Campaigns::TriggerOneoffCampaignJob.perform_now(campaign)

    expect(campaign_messages_per_contact).to eq(one_message_each)
    expect(campaign.reload).to be_completed
  end

  it 'leaves the campaign to a run that is still going' do
    config = ActiveRecord::Base.connection_db_config.configuration_hash
    other_run = PG.connect(host: config[:host], port: config[:port], user: config[:username], password: config[:password], dbname: config[:database])
    other_run.exec_params('SELECT pg_advisory_lock(hashtext($1), $2)', [described_class::RUN_LOCK, campaign.id])

    described_class.new(campaign: campaign).perform

    expect(campaign_messages_per_contact).to be_empty
    expect(campaign.reload).to be_active
  ensure
    other_run&.close
  end
end

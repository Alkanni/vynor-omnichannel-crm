require 'rails_helper'

# Adversarial QA of one-off WhatsApp campaigns (#409): a run that stops part way through its audience, as when the
# worker is stopped or one contact raises, and the run the scheduler starts again afterwards. Examples marked pending
# reproduce an open bug and fail loudly once it is fixed.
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

  def campaign_messages_per_contact
    Message.where("messages.additional_attributes->>'campaign_id' = ?", campaign.id.to_s).joins(:conversation).pluck('conversations.contact_id').tally
  end

  # Runs the campaign with the template rendering of the second contact raising once.
  def run_interrupted
    renders = 0
    allow(Liquid::CampaignTemplateService).to receive(:new).and_wrap_original do |original, **arguments|
      renders += 1
      raise Errno::ECONNRESET, 'worker stopped' if renders == 2

      original.call(**arguments)
    end
    expect { described_class.new(campaign: campaign).perform }.to raise_error(Errno::ECONNRESET)
  end

  it 'sends the template to every contact of the audience once and completes' do
    described_class.new(campaign: campaign).perform

    expect(campaign_messages_per_contact).to eq(contacts.to_h { |contact| [contact.id, 1] })
    expect(campaign.reload).to be_completed
  end

  it 'never sends a contact the template twice when it runs again before completing' do
    run_interrupted

    begin
      described_class.new(campaign: campaign.reload).perform
    rescue ActiveRecord::RecordInvalid
      nil
    end

    expect(campaign_messages_per_contact.values).to all(eq(1))
  end

  it 'resumes the rest of the audience when it runs again after stopping part way',
     pending: 'Bug #411: the second run raises RecordInvalid on the first contact' do
    run_interrupted

    described_class.new(campaign: campaign.reload).perform

    expect(campaign_messages_per_contact).to eq(contacts.to_h { |contact| [contact.id, 1] })
    expect(campaign.campaign_recipients.count).to eq(3)
    expect(campaign.reload).to be_completed
  end
end

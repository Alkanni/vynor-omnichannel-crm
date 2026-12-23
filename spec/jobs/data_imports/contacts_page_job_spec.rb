require 'rails_helper'

# K05 (#393): a 2xx page that cannot be read, or a Freshdesk next link that cannot be followed,
# fails the import at the page it reached instead of finishing it as completed.
RSpec.describe DataImports::ContactsPageJob do
  include ActiveJob::TestHelper

  let(:account) { create(:account) }
  let(:run_id) { 'run-1' }
  let(:json_headers) { { 'Content-Type' => 'application/json' } }

  before { account.enable_features!('data_import') }

  shared_examples 'a failed import that can resume at its page' do |page_job, import_job, cursor|
    it 'fails after the client retries, keeps the cursor, and resumes there on restart', :aggregate_failures do
      perform_enqueued_jobs(only: page_job) { page_job.perform_later(data_import, cursor, run_id) }

      expect(page_request).to have_been_made.times(3)
      expect(data_import.reload).to be_failed
      expect(data_import.cursor.dig('contacts', 'starting_after')).to eq(cursor)

      expect(DataImports::RestartService.new(account: account, data_import: data_import).perform).to eq(:enqueue)
      new_run_id = data_import.reload.active_import_run_id
      expect { import_job.perform_now(data_import, new_run_id) }
        .to have_enqueued_job(page_job).with(data_import, cursor, new_run_id)
    end
  end

  describe 'Intercom' do
    let(:data_import) do
      create(:data_import, :intercom, account: account, import_types: %w[contacts], status: :processing,
                                      cursor: { 'contacts' => { 'starting_after' => 'cursor-2' } },
                                      source_metadata: { DataImport::ACTIVE_INTERCOM_IMPORT_RUN_ID_KEY => run_id })
    end
    let(:page_request) do
      stub_request(:get, 'https://api.intercom.io/contacts')
        .with(query: { per_page: 50, starting_after: 'cursor-2' })
        .to_return(status: 200, body: page_body, headers: json_headers)
    end

    before { page_request }

    context 'when a middle page is malformed JSON' do
      let(:page_body) { '{"type":"list","data":[' }

      it_behaves_like 'a failed import that can resume at its page',
                      DataImports::Intercom::ContactsPageJob, DataImports::Intercom::ImportJob, 'cursor-2'
    end

    context 'when a middle page is empty' do
      let(:page_body) { '' }

      it_behaves_like 'a failed import that can resume at its page',
                      DataImports::Intercom::ContactsPageJob, DataImports::Intercom::ImportJob, 'cursor-2'
    end
  end

  describe 'Freshdesk' do
    let(:data_import) do
      create(:data_import, :freshdesk, account: account, import_types: %w[contacts], status: :processing,
                                       cursor: { 'contacts' => { 'starting_after' => 2 } },
                                       source_metadata: { 'domain' => 'acme.freshdesk.com', DataImport::ACTIVE_IMPORT_RUN_ID_KEY => run_id })
    end
    let(:page_request) do
      stub_request(:get, 'https://acme.freshdesk.com/api/v2/contacts')
        .with(query: { page: 2, per_page: 100 })
        .to_return(status: 200, body: page_body, headers: json_headers.merge(page_headers))
    end
    let(:page_headers) { {} }

    before { page_request }

    context 'when a middle page is malformed JSON' do
      let(:page_body) { '[{"id": 1' }

      it_behaves_like 'a failed import that can resume at its page',
                      DataImports::Freshdesk::ContactsPageJob, DataImports::Freshdesk::ImportJob, 2
    end

    context 'when a middle page is empty' do
      let(:page_body) { '' }

      it_behaves_like 'a failed import that can resume at its page',
                      DataImports::Freshdesk::ContactsPageJob, DataImports::Freshdesk::ImportJob, 2
    end

    context 'when the next page link cannot be followed' do
      let(:page_body) { '[]' }
      let(:page_headers) { { 'Link' => '<https://acme.freshdesk.com/api/v2/contacts?page=abc>; rel="next"' } }

      it_behaves_like 'a failed import that can resume at its page',
                      DataImports::Freshdesk::ContactsPageJob, DataImports::Freshdesk::ImportJob, 2
    end
  end
end

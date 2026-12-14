require 'rails_helper'

RSpec.describe 'AI Agent product imports API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:other_admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:ai_agent) { create(:ai_agent, account: account) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/product_imports" }
  let(:header) { AiAgent::ProductImport::COLUMNS.join(',') }
  let(:csv) { "#{header}\nsimple,,FLT-1,Filter,,Toyota,,,85000,,,,20\nsimple,,FLT-2,,,,,,,,,,\n" }

  def upload(content, name = 'products.csv')
    Tempfile.create(['upload', File.extname(name)]) do |tempfile|
      tempfile.write(content)
      tempfile.close
      Rack::Test::UploadedFile.new(tempfile.path, 'text/csv', original_filename: name)
    end
  end

  def preview(user = admin, content = csv)
    post base_url, params: { file: upload(content) }, headers: user.create_new_auth_token
    AiAgent::ProductImport.find(response.parsed_body['id'])
  end

  describe 'POST create' do
    it 'previews the file without changing any product or option (AC5)' do
      post base_url, params: { file: upload(csv) }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('filename' => 'products.csv', 'file_format' => 'csv', 'status' => 'previewed',
                                              'user' => { 'id' => admin.id, 'name' => admin.name })
      expect(response.parsed_body['summary']['preview']).to include('create' => 1, 'invalid' => 1)
      expect(response.parsed_body['rows'].pluck('row', 'status')).to eq([[2, 'create'], [3, 'invalid']])
      expect(response.parsed_body['groups'].first.keys).to contain_exactly('key', 'rows', 'status', 'new_options')
      expect([AiAgent::Product.count, AiAgent::ProductOption.count]).to eq([0, 0])
    end

    it 'refuses a file that cannot be imported, without a preview (AC1)' do
      post base_url, params: { file: upload("#{header}\n") }, headers: admin.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['message']).to eq('The file has no product rows. Add the products below the header row')

      post base_url, params: { file: 'not a file' }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
      expect(AiAgent::ProductImport.count).to eq(0)
    end
  end

  describe 'GET template' do
    let(:template_url) { "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/products/template" }

    it 'returns the template as XLSX or CSV (AC2)' do
      get "#{template_url}.csv", headers: admin.create_new_auth_token
      expect(response.body).to eq("#{header}\n")
      expect(response.headers['Content-Disposition']).to include('products-template.csv')

      get "#{template_url}.xlsx", headers: admin.create_new_auth_token
      expect(response.body).to start_with('PK')
      expect(response.headers['Content-Disposition']).to include('products-template.xlsx')

      get "#{template_url}.xls", headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'POST confirm' do
    it 'queues the import once, a second confirmation finding it queued already (AC8)' do
      import = preview

      expect do
        post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token
      end.to have_enqueued_job(AiAgents::ProductImportJob).with(import).exactly(:once)
      expect(response.parsed_body).to include('status' => 'queued', 'confirmed_at' => be_present)

      expect do
        post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token
      end.not_to have_enqueued_job(AiAgents::ProductImportJob)
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to eq('This import was already confirmed')
    end

    it 'refuses an expired preview and one that changes nothing' do
      import = preview
      import.update!(expires_at: 1.minute.ago)
      post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token
      expect(response.parsed_body['error']).to eq('This preview expired. Upload the file again')

      import = preview(admin, "#{header}\nsimple,,FLT-2,,,,,,,,,,\n")
      post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token
      expect(response.parsed_body['error']).to eq('This file changes no product')
      expect(import.reload.status).to eq('previewed')
    end

    it 'records the result of each row in the history once saved (AC10)' do
      import = preview

      perform_enqueued_jobs { post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token }
      get "#{base_url}/#{import.id}", headers: other_admin.create_new_auth_token

      expect(response.parsed_body).to include('status' => 'completed', 'filename' => 'products.csv',
                                              'user' => { 'id' => admin.id, 'name' => admin.name })
      expect(response.parsed_body['summary']['result']).to eq('created' => 1, 'invalid' => 1)
      expect(response.parsed_body['rows'].pluck('result')).to eq(%w[created invalid])
      expect(response.parsed_body['rows'].second['errors'].pluck('field')).to eq(%w[name price])
      expect(ai_agent.products.pluck(:sku)).to eq(['FLT-1'])
    end
  end

  describe 'DELETE destroy' do
    it 'cancels a preview without changing any product, but not a confirmed import (AC5)' do
      import = preview
      delete "#{base_url}/#{import.id}", headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(AiAgent::ProductImport.exists?(import.id)).to be(false)

      import = preview
      post "#{base_url}/#{import.id}/confirm", headers: admin.create_new_auth_token
      delete "#{base_url}/#{import.id}", headers: admin.create_new_auth_token
      expect(response).to have_http_status(:unprocessable_entity)
      expect([AiAgent::Product.count, AiAgent::ProductOption.count]).to eq([0, 0])
    end
  end

  describe 'GET index' do
    it 'lists the confirmed imports, newest first, without their rows' do
      preview
      first = preview.tap { |import| import.update!(status: 'completed') }
      second = preview.tap { |import| import.update!(status: 'failed') }

      get base_url, headers: admin.create_new_auth_token

      expect(response.parsed_body['payload'].pluck('id')).to eq([second.id, first.id])
      expect(response.parsed_body['payload'].first).not_to have_key('rows')
      expect(response.parsed_body['meta']).to eq('count' => 2, 'current_page' => 1)
    end
  end

  describe 'access (AC12)' do
    it 'is unauthorized for agents on every endpoint' do
      import = preview
      requests = [[:get, base_url], [:post, base_url], [:get, "#{base_url}/#{import.id}"], [:post, "#{base_url}/#{import.id}/confirm"],
                  [:delete, "#{base_url}/#{import.id}"], [:get, "/api/v1/accounts/#{account.id}/ai_agents/#{ai_agent.id}/products/template.csv"]]

      requests.each do |method, url|
        public_send(method, url, headers: agent.create_new_auth_token)
        expect(response).to have_http_status(:unauthorized)
      end
    end

    it 'does not find the preview of another user, agent, or account' do
      import = preview
      other_agent = create(:ai_agent, account: account)
      other_account_admin = create(:user, account: create(:account), role: :administrator)

      post "#{base_url}/#{import.id}/confirm", headers: other_admin.create_new_auth_token
      expect(response).to have_http_status(:not_found)
      delete "#{base_url}/#{import.id}", headers: other_admin.create_new_auth_token
      expect(response).to have_http_status(:not_found)
      get "/api/v1/accounts/#{account.id}/ai_agents/#{other_agent.id}/product_imports/#{import.id}", headers: admin.create_new_auth_token
      expect(response).to have_http_status(:not_found)
      get "/api/v1/accounts/#{other_account_admin.accounts.first.id}/ai_agents/#{ai_agent.id}/product_imports/#{import.id}",
          headers: other_account_admin.create_new_auth_token
      expect(response).to have_http_status(:not_found)
      expect(import.reload.status).to eq('previewed')
    end
  end
end

require 'rails_helper'

RSpec.describe DataImports::Intercom::Client do
  let(:client) { described_class.new(access_token: 'intercom-token') }

  describe '#list_contacts' do
    it 'wraps transport failures in a retryable client error', :aggregate_failures do
      allow(HTTParty).to receive(:get).and_raise(SocketError, 'getaddrinfo failed')

      expect { client.list_contacts }.to raise_error do |error|
        expect(error.class.name).to eq('DataImports::Intercom::Client::Error')
        expect(error.message).to eq('Intercom API request failed before receiving a response: getaddrinfo failed')
        expect(error.body).to include(transport_error_class: 'SocketError')
      end
    end

    it 'returns a readable page' do
      stub_request(:get, 'https://api.intercom.io/contacts?per_page=50')
        .to_return(status: 200, body: '{"type":"list","data":[]}', headers: { 'Content-Type' => 'application/json' })

      expect(client.list_contacts).to eq('type' => 'list', 'data' => [])
    end

    ['{"type":"list","data":[', '', '[]'].each do |body|
      it "raises a retryable client error for a 2xx body of #{body.inspect}", :aggregate_failures do
        stub_request(:get, 'https://api.intercom.io/contacts?per_page=50')
          .to_return(status: 200, body: body, headers: { 'Content-Type' => 'application/json' })

        expect { client.list_contacts }.to raise_error do |error|
          expect(error.class.name).to eq('DataImports::Intercom::Client::Error')
          expect(error.status).to eq(200)
          expect(error.message).to eq('Intercom API returned an unreadable response with status 200')
        end
      end
    end
  end
end

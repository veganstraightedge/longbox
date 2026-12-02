require 'rack/test'

RSpec.describe Longbox::OPDSService do
  include Rack::Test::Methods

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  it 'listens on 127.0.0.1:8080 unless told otherwise' do
    service = described_class.new library:, environment: {}

    expect(service.url).to eq 'http://127.0.0.1:8080/opds'
  end

  it 'listens where it is told' do
    service = described_class.new library:, bind: '0.0.0.0', port: 9000, environment: {}

    expect(service.url).to eq 'http://0.0.0.0:9000/opds'
  end

  describe 'auth' do
    let(:app) { described_class.new(library:, **arguments).app }

    context 'without a user and password' do
      let(:arguments) { { environment: {} } }

      it 'needs none' do
        get '/opds'

        expect(last_response.status).to eq 200
      end
    end

    context 'with a user and password in the environment' do
      let(:arguments) { { environment: { 'LONGBOX_USER' => 'reader', 'LONGBOX_PASSWORD' => 'secret' } } }

      it 'asks for them' do
        get '/opds'

        expect(last_response.status).to eq 401
      end
    end

    context 'with a user and password given too' do
      let(:arguments) do
        { user: 'given', password: 'pass', environment: { 'LONGBOX_USER' => 'reader', 'LONGBOX_PASSWORD' => 'secret' } }
      end

      it 'prefers the ones given' do
        basic_authorize 'given', 'pass'
        get '/opds'

        expect(last_response.status).to eq 200
      end
    end
  end
end

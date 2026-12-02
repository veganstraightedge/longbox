require 'webmock/rspec'

RSpec.describe Longbox::Sources do
  subject(:sources) { described_class.new library:, credentials: }

  let(:library)     { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:catalog)     { 'https://longbox.example/opds' }
  let(:paper_girls) { 'https://longbox.example/opds/issues/a7b6d8a2e48defcb2b8434e1d23ff0cd05c5627457eecbcfee5d4e651bb6cc57/file/Paper%20Girls%20001%20%282015%29.cbz' }
  let(:credentials) do
    path = File.join temporary_folder, 'credentials.yml'
    FileUtils.cp fixture_path('credentials/credentials.yml'), path
    File.chmod 0o600, path

    Longbox::Credentials.new environment: {}, path:
  end

  # Answers the URL with a saved fixture file, only when signed in as the credentials file says
  def serve url, fixture, type
    body = File.binread fixture_path(fixture)

    stub_request(:get, url).with(basic_auth: %w[reader secret]).to_return(body:, headers: { 'Content-Type' => type })
  end

  before do
    serve catalog, 'opds-catalog/root.xml', OPDS::MediaType::NAVIGATION_FEED
    serve "#{catalog}/opensearch.xml", 'opds-catalog/opensearch.xml', OPDS::MediaType::OPEN_SEARCH_DESCRIPTION
    serve "#{catalog}/search?q=paper", 'opds-catalog/search-paper.xml', OPDS::MediaType::ACQUISITION_FEED
    serve paper_girls, 'libraries/sample/Inbox/Paper Girls 001 (2015).cbz', 'application/vnd.comicbook+zip'

    sources.add name: "Friend's Longbox", kind: 'opds', url: catalog
  end

  it 'keeps an OPDS catalog in _longbox/sources.yml by its URL, with no secrets' do
    saved = YAML.safe_load_file library.state_path('sources.yml')

    expect(saved).to eq('sources' => [{ 'name' => "Friend's Longbox", 'kind' => 'opds', 'url' => catalog }])
  end

  it 'lists it' do
    expect(sources.all.map { [it.name, it.kind, it.location] }).to eq [["Friend's Longbox", 'opds', catalog]]
  end

  it "searches it, signing in with the credentials file's username and password" do
    found = sources.search 'paper'

    expect(found.map { [it.source, it.item.title, it.item.id] }).to eq [["Friend's Longbox", 'Paper Girls #1', paper_girls]]
  end

  it 'downloads from it into the library' do
    FileUtils.rm_rf File.join(library.path, 'Inbox')
    results = sources.download "Friend's Longbox", [paper_girls]

    expect(results.map { [it.status, it.path] }).to eq [[:imported, 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz']]
  end

  it 'refuses a URL that is not http or https' do
    expect { sources.add name: 'Local', kind: 'opds', url: 'file:///etc' }.to raise_error Longbox::Error, /http/
  end
end

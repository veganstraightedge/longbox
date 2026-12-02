require 'rack/test'

# Opening, scanning, searching, reading and serving a library never write its _longbox.yml.
RSpec.describe Longbox::Library do
  include Rack::Test::Methods

  context "when a library from Longbox's scripts is only read" do
    let(:library_path) { copy_fixture 'libraries/scripts-era' }
    let(:config_path)  { File.join library_path, '_longbox.yml' }
    let(:library)      { described_class.new path: library_path, data_home: temporary_folder }
    let(:app)          { Longbox::OPDSServer.new(library:).to_app }
    let!(:original)    { File.binread config_path }

    def unchanged? = File.binread(config_path) == original

    it 'is unchanged by opening it' do
      library.config
      library.id
      library.content_roots

      expect(unchanged?).to be true
    end

    it 'is unchanged by scanning it, its id derived for the index' do
      Longbox::Scanner.new(library:).scan

      expect(unchanged?).to be true
      expect(library.index_folder).to end_with library.config.id
    end

    it 'is unchanged by searching, listing and checking it' do
      Longbox::Scanner.new(library:).scan
      issues = Longbox::Search.new(library:).issues 'series:saga'
      Longbox::Catalog.new(issues).series
      Longbox::Doctor.new(library:).report deep: true

      expect(unchanged?).to be true
    end

    it 'is unchanged by serving it, even while reading' do
      Longbox::Scanner.new(library:).scan
      feed = OPDS::Feed.from_atom(get('/opds/publishers/Image').body)
      get '/opds'
      get '/opds/v2/recent'
      get '/opds/search?q=saga'
      get feed.publications.first.acquisition_links.first.href
      get feed.publications.first.page_stream_link.page_href(page_number: 0)

      expect(unchanged?).to be true
    end

    it 'keeps its sync destination when its settings are changed' do
      library.config.tags = ['(digital)', '(c2c)']
      library.config.save
      saved = YAML.safe_load_file config_path

      expect(saved['sync_destination']).to eq '/Volumes/Longbox Spec Drive That Is Never Mounted/Longbox'
    end
  end
end

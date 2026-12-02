require 'rack/test'
require 'vips'

RSpec.describe Longbox::OPDSServer do
  include Rack::Test::Methods

  let(:folder)  { copy_fixture 'libraries/split' }
  let(:library) { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: temporary_folder }
  let(:app)     { described_class.new(library:).to_app }
  let(:saga)    { library.index.find root: 'archive', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

  def atom path
    get path
    OPDS::Feed.from_atom last_response.body
  end

  def json path
    get path
    OPDS::Feed.from_json last_response.body
  end

  before do
    FileUtils.cp fixture_path('archives/large_pages.cbz'), File.join(folder, 'laptop/Inbox')
    Longbox::Scanner.new(library:).scan
  end

  describe 'the root' do
    it 'redirects / to the OPDS 1.2 catalog' do
      get '/'

      expect([last_response.status, last_response.location]).to eq [302, '/opds']
    end

    it 'navigates to publishers, series, Lists, recently added and search, in Atom' do
      feed = atom '/opds'

      expect(last_response.content_type).to eq OPDS::MediaType::NAVIGATION_FEED
      expect(feed.navigation.map(&:title)).to eq ['Publishers', 'Series', 'Lists', 'Recently Added', 'Search']
      expect(feed.search_link.href).to eq '/opds/opensearch.xml'
    end

    it 'navigates the same in JSON' do
      feed = json '/opds/v2'

      expect(last_response.content_type).to eq 'application/opds+json'
      expect(feed.navigation.map(&:href)).to eq %w[/opds/v2/publishers /opds/v2/series /opds/v2/lists /opds/v2/recent
                                                   /opds/v2/search]
      expect(feed.search_link.expand(query: 'saga')).to eq '/opds/v2/search?query=saga'
    end
  end

  describe 'navigation' do
    it 'lists publishers' do
      expect(atom('/opds/publishers').navigation.map(&:title)).to eq ['(no publisher) (1)', 'Image (2)']
    end

    it 'lists the issues of a publisher' do
      feed = atom '/opds/publishers/Image'

      expect(last_response.content_type).to eq OPDS::MediaType::ACQUISITION_FEED
      expect(feed.publications.map(&:title)).to eq ['Big Pages #1', 'Saga #1: Chapter One']
    end

    it 'lists series, and the issues of one' do
      series = atom('/opds/series').navigation.find { it.title.start_with? 'Saga' }

      expect(series.title).to eq 'Saga v01 (2012) (1)'
      expect(atom(series.href).publications.map(&:title)).to eq ['Saga #1: Chapter One']
    end

    it 'lists Lists, and the issues of one' do
      FileUtils.mkdir_p File.join(folder, 'laptop/_longbox/lists')
      list = Longbox::ReadingLists.new(library:).create 'Favorites'
      list.add saga.reference
      list.save

      expect(atom('/opds/lists').navigation.map(&:title)).to eq ['Favorites (1)']
      expect(atom('/opds/lists/favorites').publications.map(&:title)).to eq ['Saga #1: Chapter One']
    end

    it 'lists recently added issues, newest first, however old their files are' do
      FileUtils.cp File.join(folder, 'laptop/Inbox/Paper Girls 001 (2015).cbz'),
                   File.join(folder, 'laptop/Inbox/Paper Girls 002 (2015).cbz')
      FileUtils.touch File.join(folder, 'laptop/Inbox/Paper Girls 002 (2015).cbz'), mtime: Time.utc(2000)
      Longbox::Scanner.new(library:).scan

      expect(atom('/opds/recent').publications.first.links.first.href).to end_with 'Paper%20Girls%20002%20%282015%29.cbz'
    end

    it 'is not found for a List it does not have' do
      get '/opds/lists/nothing'

      expect(last_response.status).to eq 404
    end
  end

  describe 'search' do
    it 'describes itself with OpenSearch' do
      get '/opds/opensearch.xml'
      description = OPDS::OpenSearchDescription.from_xml last_response.body

      expect(description.atom_url.search_href(terms: 'saga')).to eq '/opds/search?q=saga'
    end

    it "searches with the library's query syntax" do
      expect(atom('/opds/search?q=writer%3Avaughan+year%3A2015').publications.map(&:title)).to eq ['Paper Girls #1']
      expect(json('/opds/v2/search?query=series%3Asaga').publications.map(&:title)).to eq ['Saga #1: Chapter One']
    end
  end

  describe 'the read facet' do
    before { Longbox::Progress.new(library:).mark saga, read: true }

    it 'offers all, read and unread on acquisition feeds, with all active' do
      group = atom('/opds/publishers/Image').facet_groups.first

      expect(group.title).to eq 'Read'
      expect(group.links.map { [it.title, it.href] }).to eq [
        ['All', '/opds/publishers/Image'],
        ['Read', '/opds/publishers/Image?read=yes'],
        ['Unread', '/opds/publishers/Image?read=no']
      ]
      expect(group.active_link.title).to eq 'All'
    end

    it 'lists only read issues' do
      feed = atom '/opds/publishers/Image?read=yes'

      expect(feed.publications.map(&:title)).to eq ['Saga #1: Chapter One']
      expect(feed.facet_groups.first.active_link.title).to eq 'Read'
    end

    it 'lists only unread issues, in JSON too' do
      expect(json('/opds/v2/recent?read=no').publications.map(&:title)).not_to include 'Saga #1: Chapter One'
    end

    it 'keeps the facet when paging' do
      stub_const 'Longbox::OPDSCatalog::PAGE_SIZE', 1

      expect(atom('/opds/recent?read=no').next_link.href).to eq '/opds/recent?read=no&page=2'
    end
  end

  describe 'paging' do
    before { stub_const 'Longbox::OPDSCatalog::PAGE_SIZE', 2 }

    it 'pages acquisition feeds' do
      first  = atom '/opds/recent'
      second = atom first.next_link.href

      expect(first.publications.size).to eq 2
      expect(first.number_of_items).to eq 3
      expect(second.publications.size).to eq 1
      expect(second.next_link).to be_nil
      expect(second.previous_link.href).to eq '/opds/recent'
    end
  end

  describe 'a publication' do
    let(:publication) { atom('/opds/publishers/Image').publications.find { it.title.start_with? 'Saga' } }

    it 'serves the first reachable copy of a file there are several of' do
      FileUtils.cp File.join(folder, 'drive', saga.path), File.join(folder, 'laptop/Inbox/Saga copy.cbz')
      Longbox::Scanner.new(library:).scan
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
      get "/opds/issues/#{saga.fingerprint}/file"

      expect(last_response.status).to eq 200
      expect(last_response.headers['content-disposition']).to include 'Saga copy.cbz'
    end

    it "is addressed by its file's fingerprint, so its links last through rebuilding the index" do
      href = publication.acquisition_links.first.href
      File.delete library.index.path
      rebuilt = Longbox::Library.new path: library.path, data_home: library.data_home
      Longbox::Scanner.new(library: rebuilt).scan
      get href

      expect(href).to eq "/opds/issues/#{saga.fingerprint}/file/Saga%20v01%20001%20%282012%29.cbz"
      expect(last_response.status).to eq 200
    end

    it 'has its details' do
      expect([publication.authors.map(&:name), publication.publisher,
              publication.published]).to eq [['Brian K. Vaughan'], 'Image', '2012']
    end

    it 'links its file to download, as a comic book zip' do
      link = publication.acquisition_links.first
      get link.href

      expect(link.type).to eq 'application/vnd.comicbook+zip'
      expect(last_response.content_type).to eq 'application/vnd.comicbook+zip'
      expect(last_response.body.bytesize).to eq saga.size
    end

    it 'links its cover' do
      get publication.cover_link.href

      expect(last_response.content_type).to eq 'image/jpeg'
    end

    it 'streams its pages, with the last page read from progress' do
      Longbox::Progress.new(library:).record saga, page: 1, pages: 2
      link = atom('/opds/publishers/Image').publications.find { it.title.start_with? 'Saga' }.page_stream_link

      expect([link.page_stream.count, link.page_stream.last_read]).to eq [2, 1]

      get link.page_href(page_number: 1)

      expect([last_response.status, last_response.content_type]).to eq [200, 'image/jpeg']
    end

    it "records the page streamed as the issue's progress" do
      link = publication.page_stream_link
      get link.page_href(page_number: 0)

      expect(Longbox::Progress.new(library:).entry(saga).to_h.slice(:page, :pages,
                                                                    :read)).to eq(page: 1, pages: 2, read: false)
    end

    it 'marks the issue read on its last page' do
      get publication.page_stream_link.page_href(page_number: 1)

      expect(Longbox::Progress.new(library:).entry(saga).read).to be true
    end

    it 'scales streamed pages to a maximum width' do
      big = atom('/opds/publishers/Image').publications.find { it.title.start_with? 'Big' }
      get big.page_stream_link.page_href(page_number: 0, max_width: 300)
      image = Vips::Image.new_from_buffer last_response.body, ''

      expect([image.width, image.height]).to eq [300, 450]
    end

    it 'is listed without acquisition or streaming links while its drive is unplugged' do
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
      # In Atom, an entry without acquisition links reads back as navigation, so this reads the JSON
      offline = json('/opds/v2/publishers/Image').publications.find { it.title.start_with? 'Saga' }

      expect([offline.acquisition_links, offline.page_stream_link]).to eq [[], nil]
    end

    it 'keeps its cover, saved when scanned, while its drive is unplugged' do
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
      offline = json('/opds/v2/publishers/Image').publications.find { it.title.start_with? 'Saga' }
      get offline.cover_link.href

      expect([last_response.status, last_response.content_type]).to eq [200, 'image/jpeg']
    end

    it 'has no cover while its drive is unplugged if none was saved' do
      FileUtils.rm_rf File.join(library.index_folder, 'covers')
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
      offline = json('/opds/v2/publishers/Image').publications.find { it.title.start_with? 'Saga' }

      expect(offline.cover_link).to be_nil
    end
  end

  describe 'HTTP Basic auth' do
    let(:app) { described_class.new(library:).to_app user: 'reader', password: 'secret' }

    it 'asks for a user and password' do
      get '/opds'

      expect(last_response.status).to eq 401
    end

    it 'serves with them' do
      basic_authorize 'reader', 'secret'
      get '/opds'

      expect(last_response.status).to eq 200
    end
  end
end

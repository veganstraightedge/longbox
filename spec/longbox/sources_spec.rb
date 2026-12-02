RSpec.describe Longbox::Sources do
  subject(:sources) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:shop)    { fixture_path 'sources/shop' }

  before { sources.add name: 'Shop', kind: 'folder', root: shop }

  it 'keeps the sources in _longbox/sources.yml' do
    saved = YAML.safe_load_file library.state_path('sources.yml')

    expect(saved).to eq('sources' => [{ 'name' => 'Shop', 'kind' => 'folder', 'root' => shop }])
  end

  it 'lists the sources' do
    expect(sources.all.map { [it.name, it.kind, it.location] }).to eq [['Shop', 'folder', shop]]
  end

  it 'refuses a second source with the same name' do
    expect { sources.add name: 'shop', kind: 'folder', root: shop }.to raise_error Longbox::Error, /already a source/
  end

  it 'refuses a kind it does not know' do
    expect { sources.add name: 'Web', kind: 'ftp', root: shop }.to raise_error Longbox::Error, /Unknown source kind: ftp/
  end

  it 'searches every source' do
    found = sources.search 'saga'

    expect(found.map { [it.source, it.item.id] }).to eq [['Shop', 'Image/Saga/Saga v01 002 (2012).cbz']]
  end

  it 'downloads into the Inbox, then imports' do
    FileUtils.rm_rf File.join(library.path, 'Publishers/Image')
    results = sources.download 'Shop', ['Image/Saga/Saga v01 002 (2012).cbz']

    imported = results.map { [it.status, it.path] }

    expect(imported).to eq [[:imported, 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz']]
    expect(File.exist?(File.join(shop, 'Image/Saga/Saga v01 002 (2012).cbz'))).to be true
  end

  it "browses a source's top level: groups, then items" do
    listing = sources.browse 'Shop'

    expect(listing.groups.map { [it.id, it.title] }).to eq [%w[Image Image]]
    expect(listing.items.map(&:id)).to eq ['Paper Girls 001 (2015).cbz']
  end

  it 'browses a page at a time, from a cursor' do
    paged = described_class.new library:, page_size: 1

    first_page = paged.browse 'Shop'
    second     = paged.browse 'Shop', cursor: first_page.next_cursor

    expect([first_page.groups.size, first_page.items.size, first_page.next_cursor]).to eq [1, 0, '1']
    expect([second.items.map(&:id), second.next_cursor]).to eq [['Paper Girls 001 (2015).cbz'], nil]
  end

  it 'browses into a group' do
    expect(sources.browse('Shop', group_id: 'Image').groups.map(&:id)).to eq ['Image/Saga']
  end

  it 'removes a source' do
    sources.remove 'shop'

    expect(sources.all).to eq []
    expect { sources.remove 'Shop' }.to raise_error Longbox::Error, /No source named Shop/
  end

  it 'refuses a source it does not have' do
    expect { sources.download 'Nowhere', ['x.cbz'] }.to raise_error Longbox::Error, /No source named Nowhere/
  end
end

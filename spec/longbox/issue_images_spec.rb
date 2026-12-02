require 'vips'

RSpec.describe Longbox::IssueImages do
  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:issue)   { library.index.find root: 'main', path: 'Inbox/large_pages.cbz' }
  let(:images)  { described_class.new library:, issue: }

  def size_of(data) = Vips::Image.new_from_buffer(data, '').then { [it.width, it.height] }

  before do
    FileUtils.cp fixture_path('archives/large_pages.cbz'), File.join(library.path, 'Inbox')
    Longbox::Scanner.new(library:, covers: false).scan
  end

  it 'counts the pages' do
    expect(images.page_count).to eq 2
  end

  it 'reads a page, numbered from 0, as a JPEG' do
    page = images.page 1

    expect(page.content_type).to eq 'image/jpeg'
    expect(page.data.byteslice(0, 2)).to eq "\xFF\xD8".b
    expect(size_of(page.data)).to eq [1200, 1800]
  end

  it 'scales a page down to a maximum width, as a JPEG' do
    page = images.page 0, max_width: 600

    expect(page.content_type).to eq 'image/jpeg'
    expect(size_of(page.data)).to eq [600, 900]
  end

  it 'never scales a page up' do
    expect(size_of(images.page(0, max_width: 4000).data)).to eq [1200, 1800]
  end

  it 'refuses a page that is not there' do
    expect { images.page 2 }.to raise_error Longbox::Error, /No page 2/
  end

  it 'makes a cover no bigger than 600 pixels on its longest side' do
    expect(size_of(images.cover.data)).to eq [400, 600]
  end

  it 'uses a saved cover from the covers folder when there is one' do
    covers = File.join library.index_folder, 'covers'
    FileUtils.mkdir_p covers
    File.binwrite File.join(covers, "#{issue.fingerprint}.jpg"), Vips::Image.black(10, 15).jpegsave_buffer
    FileUtils.mv File.join(library.path, 'Inbox/large_pages.cbz'), File.join(library.path, 'gone.cbz')

    expect(size_of(images.cover.data)).to eq [10, 15]
  end

  it 'has no cover for a comic whose cover it cannot read' do
    File.write File.join(library.path, 'Inbox/large_pages.cbz'), 'not a zip file'

    expect(images.cover).to be_nil
  end

  it 'has no cover or pages for an issue it cannot reach' do
    FileUtils.mv File.join(library.path, 'Inbox/large_pages.cbz'), File.join(library.path, 'gone.cbz')

    expect(images.cover).to be_nil
    expect(images.page_count).to be_nil
  end
end

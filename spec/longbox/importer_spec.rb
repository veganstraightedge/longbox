RSpec.describe Longbox::Importer do
  let(:library)   { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:downloads) { temporary_folder }

  def download name, as: File.basename(name)
    path = File.join downloads, as
    FileUtils.cp fixture_path(name), path

    path
  end

  def import(*paths, move: false) = described_class.new(library:).import(paths, move:)

  it 'copies a comic into the Inbox' do
    source = download 'archives/with_comicinfo.cbz', as: 'saga 2.cbz'
    library.config.organize = false
    results = import source

    expect(results.map { [it.status, it.path] }).to eq [[:imported, 'Inbox/saga 2.cbz']]
    expect(File.exist?(File.join(library.path, 'Inbox/saga 2.cbz'))).to be true
    expect(File.exist?(source)).to be true
  end

  it 'organizes what it imports when the library is kept organized' do
    source = download 'archives/with_comicinfo.cbz', as: 'saga 2.cbz'
    FileUtils.rm_rf File.join(library.path, 'Publishers/Image')
    results = import source

    expect(results.map(&:path)).to eq ['Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz']
    expect(library.index.find(root: 'main', path: results.first.path).title).to eq 'Chapter Two'
  end

  it 'moves a comic in' do
    source = download 'archives/with_comicinfo.cbz', as: 'saga 2.cbz'
    library.config.organize = false
    import source, move: true

    expect(File.exist?(source)).to be false
  end

  it 'converts a .cbr to .cbz' do
    source = download 'archives/with_comicinfo.cbr'
    library.config.organize = false
    results = import source

    expect(results.map(&:path)).to eq ['Inbox/with_comicinfo.cbz']
    expect(ComicBook.new(File.join(library.path, 'Inbox/with_comicinfo.cbz')).info.series).to eq 'The Amazing Spider-Man'
  end

  it 'skips a comic whose name is taken in the Inbox' do
    source = download 'archives/with_comicinfo.cbz', as: 'Paper Girls 001 (2015).cbz'

    expect(import(source).map(&:status)).to eq [:exists]
  end

  it 'skips files that are not comics, or missing' do
    notes = File.join downloads, 'notes.txt'
    File.write notes, 'notes'

    expect(import(notes, File.join(downloads, 'gone.cbz')).map(&:status)).to eq %i[not_a_comic missing]
  end
end

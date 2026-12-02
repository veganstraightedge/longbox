RSpec.describe Longbox::CLI do
  let(:library_path) { copy_fixture 'libraries/sample' }

  around do |example|
    data_home = ENV.fetch('XDG_DATA_HOME', nil)
    ENV['XDG_DATA_HOME'] = temporary_folder
    example.run
  ensure
    ENV['XDG_DATA_HOME'] = data_home
  end

  def run *arguments, library: library_path
    output = StringIO.new
    original = $stdout
    $stdout = output
    described_class.start [*arguments, '--library', library]
    output.string
  ensure
    $stdout = original
  end

  def scanned(*)
    run 'scan'
    run(*)
  end

  it 'prints its version' do
    expect(run('version')).to eq "#{Longbox::VERSION}\n"
  end

  it 'makes a library' do
    folder = File.join temporary_folder, 'Comics'

    expect(run('init', folder)).to include "Made a library in #{folder}"
    expect(File.exist?(File.join(folder, '_longbox.yml'))).to be true
  end

  it 'scans' do
    expect(run('scan')).to eq "Added 6, updated 0, removed 0\n"
  end

  it 'scans without saving covers' do
    run 'scan', '--no-covers'
    covers = File.join Longbox::Library.new(path: library_path).index_folder, 'covers'

    expect(Dir.exist?(covers)).to be false
  end

  it 'searches' do
    expect(scanned('search', 'writer:vaughan',
                   'number:2')).to eq "Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz\n"
  end

  it 'lists issues' do
    expect(scanned('issues', 'missing:metadata').lines.size).to eq 2
  end

  it 'lists publishers' do
    expect(scanned('publishers')).to eq "(no publisher) (1)\nDark Horse (1)\nImage (4)\n"
  end

  it 'lists series' do
    expect(scanned('series', 'publisher:image')).to eq "Image: saga (2012), 1 issue\nImage: Saga v01 (2012), 3 issues\n"
  end

  describe 'lists' do
    it 'lists the Lists' do
      expect(run('lists')).to eq "Summer Reading (3)\n"
    end

    it "shows a List's items, marking missing ones" do
      expect(scanned('lists', 'show', 'Summer Reading')).to eq <<~TEXT
        1. Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz
        2. Inbox/Paper Girls 001 (2015).cbz
        3. Inbox/Gone 001 (2020).cbz (missing)
      TEXT
    end

    it 'makes, fills, reorders, trims and deletes a List' do
      run 'scan'
      run 'lists', 'new', 'Hellboy'
      run 'lists', 'add', 'Hellboy', File.join(library_path, 'Inbox/Paper Girls 001 (2015).cbz'),
          File.join(library_path, 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz')
      run 'lists', 'move', 'Hellboy', '2', '1'
      run 'lists', 'remove', 'Hellboy', '2'

      expect(run('lists', 'show', 'Hellboy')).to eq "1. Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz\n"

      run 'lists', 'delete', 'Hellboy'

      expect(run('lists')).to eq "Summer Reading (3)\n"
    end
  end

  it 'organizes, with a dry run first' do
    run 'scan'

    planned = 'Inbox/Paper Girls 001 (2015).cbz → Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz (dry run)'

    expect(run('organize', '--dry-run')).to include planned
    expect(File.exist?(File.join(library_path, 'Inbox/Paper Girls 001 (2015).cbz'))).to be true

    run 'organize'

    expect(File.exist?(File.join(library_path, 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz'))).to be true
  end

  it 'imports' do
    source = File.join temporary_folder, 'Saga 2.cbz'
    FileUtils.cp fixture_path('archives/with_comicinfo.cbz'), source
    FileUtils.rm_rf File.join(library_path, 'Publishers/Image')

    expect(run('import', source)).to include 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz'
  end

  it 'cleans Inbox names' do
    expect(run('clean')).to include '→ Inbox/saga [Image] 003 (2012).cbz'
    expect(File.exist?(File.join(library_path, 'Inbox/saga [Image] 003 (2012).cbz'))).to be true
  end

  it 'checks the library' do
    expect(scanned('doctor')).to include 'Duplicates', 'Missing ComicInfo.xml', 'Suggested tags'
    expect(run('doctor')).not_to include 'Unreadable'
    expect(run('doctor', '--deep')).to include 'Unreadable (0)'
  end

  it 'lists and applies pending entries' do
    expect(run('pending')).to eq "Nothing pending\n"
    expect(run('pending', 'apply')).to eq "Nothing pending\n"
  end

  describe 'a pending change whose file changed since' do
    let(:paper_girls) { File.join library_path, 'Inbox/Paper Girls 001 (2015).cbz' }
    let!(:entry) do
      run 'scan'
      library = Longbox::Library.new path: library_path
      issue   = library.index.find root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz'
      queued  = Longbox::Pending.new(library:).queue_edit issue, changes: { 'Title' => 'One' }
      File.binwrite paper_girls, "#{File.binread paper_girls}x"

      queued
    end

    it 'is listed with its id' do
      expect(run('pending')).to start_with "#{entry.id}  "
    end

    it 'is a conflict, unless forced by its id' do
      expect(run('pending', 'apply')).to include 'conflict changed'
      expect(run('pending', 'apply', '--force', entry.id)).to include 'applied'
      expect(run('pending')).to eq "Nothing pending\n"
    end
  end

  it 'syncs' do
    destination = File.join temporary_folder, 'backup'

    expect(run('sync', destination)).to include 'Copied'
    expect(File.exist?(File.join(destination, '_longbox.yml'))).to be true
  end

  describe 'ComicRack reading lists' do
    let(:library_path) { copy_fixture 'libraries/lightning' }

    it 'imports one, reporting the books it cannot find' do
      output = scanned('lists', 'import', fixture_path('cbl/lightning-saga.cbl'), '--name', 'Lightning')

      expect(output).to eq <<~TEXT
        Made the List Lightning: 6 books, 4 not found
          Justice League of America #9 (2007)
          Justice Society of America #6 (2007)
          Justice League of America #10 (2007)
          Justice Society of America #7 (2007)
      TEXT
    end

    it 'exports one' do
      run 'scan'
      run 'lists', 'import', fixture_path('cbl/lightning-saga.cbl'), '--name', 'Lightning'
      path = File.join temporary_folder, 'lightning.cbl'

      expect(run('lists', 'export', 'Lightning', path)).to eq "Wrote 2 books to #{path}, leaving out 4 missing\n"
      expect(Nokogiri::XML(File.read(path)).xpath('//Book').size).to eq 2
    end
  end

  it 'watches a folder, importing what settles there' do
    folder = temporary_folder
    FileUtils.cp fixture_path('archives/with_comicinfo.cbz'), File.join(folder, 'Saga v01 002 (2012).cbz')
    FileUtils.rm_rf File.join(library_path, 'Publishers/Image')

    output = run('watch', folder, '--interval', '0', '--polls', '2')

    expect(output).to include "Watching #{folder}"
    expect(output).to include 'Saga v01 002 (2012).cbz → Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz'
  end

  it 'lists the issues in progress' do
    run 'scan'
    library = Longbox::Library.new path: library_path
    issue   = library.index.find root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz'
    Longbox::Progress.new(library:).record issue, page: 2, pages: 5

    expect(run('in-progress')).to eq "Inbox/Paper Girls 001 (2015).cbz\n"
  end

  describe 'smart lists' do
    it 'lists them with their queries' do
      expect(run('smart-lists')).to eq "Unread Image: publisher:Image read:no\n"
    end

    it 'shows the issues one matches' do
      expect(scanned('smart-lists', 'show', 'Unread Image').lines.size).to eq 3
    end

    it 'makes and deletes one' do
      run 'smart-lists', 'new', 'Vaughan', 'writer:vaughan', 'read:no'

      expect(run('smart-lists')).to include "Vaughan: writer:vaughan read:no\n"

      run 'smart-lists', 'delete', 'Vaughan'

      expect(run('smart-lists')).not_to include 'Vaughan'
    end
  end

  describe 'favorites' do
    let(:saga) { File.join library_path, 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

    it 'lists them' do
      expect(scanned('favorites')).to eq "Inbox/Paper Girls 001 (2015).cbz\n"
    end

    it 'adds and removes them' do
      run 'scan'
      run 'favorites', 'add', saga
      run 'favorites', 'remove', File.join(library_path, 'Inbox/Paper Girls 001 (2015).cbz')

      expect(run('favorites')).to eq "Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz\n"
    end
  end

  describe 'metadata' do
    around do |example|
      local_root = ENV.fetch('COMICINFO_LOCAL_ROOT', nil)
      ENV['COMICINFO_LOCAL_ROOT'] = fixture_path('comicinfo-local')
      example.run
    ensure
      ENV['COMICINFO_LOCAL_ROOT'] = local_root
    end

    let(:saga) { File.join library_path, 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

    it 'fetches matches for an issue by path' do
      expect(scanned('metadata', 'fetch', saga, '--offline')).to eq <<~TEXT
        Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz
          metron-31660  Saga (2012) #1  Metron, Grand Comics Database · Cover date 2012-03-01
      TEXT
    end

    it 'fetches matches for the issues a query finds' do
      expect(scanned('metadata', 'fetch', 'series:saga', 'number:1', '--offline')).to include 'metron-31660'
    end

    it 'applies the best match' do
      expect(scanned('metadata', 'apply', saga, '--offline')).to include 'applied'
      expect(ComicBook.new(saga).info.editor).to eq 'Eric Stephenson'
    end

    it 'applies a match by id' do
      expect(scanned('metadata', 'apply', saga, '--match', 'metron-31660', '--offline')).to include 'applied'
    end
  end

  describe 'sources' do
    before { Longbox::Sources.new(library: Longbox::Library.new(path: library_path)).add name: 'Shop', kind: 'folder', root: shop }

    let(:shop) { fixture_path 'sources/shop' }

    it 'lists them' do
      expect(run('sources', 'list')).to eq "Shop (folder): #{shop}\n"
    end

    it 'adds a folder or an OPDS catalog' do
      run 'sources', 'add', 'Drive', '--folder', '/Volumes/LongboxSpecNeverMounted/Comics'
      run 'sources', 'add', 'Friend', '--opds', 'https://longbox.example/opds'

      expect(run('sources', 'list')).to eq <<~TEXT
        Shop (folder): #{shop}
        Drive (folder): /Volumes/LongboxSpecNeverMounted/Comics
        Friend (opds): https://longbox.example/opds
      TEXT
    end

    it 'removes one' do
      run 'sources', 'remove', 'Shop'

      expect(run('sources', 'list')).to eq ''
    end

    it 'browses one: groups, then items, with their ids' do
      expect(run('sources', 'browse', 'Shop')).to eq <<~TEXT
        group  Image  Image
        item  Paper Girls 001 (2015).cbz  Paper Girls 001 (2015)
      TEXT
    end

    it 'browses into a group' do
      expect(run('sources', 'browse', 'Shop',
                 'Image/Saga')).to eq "item  Image/Saga/Saga v01 002 (2012).cbz  Saga v01 002 (2012)\n"
    end

    it 'browses from a cursor' do
      expect(run('sources', 'browse', 'Shop', '--cursor',
                 '1')).to eq "item  Paper Girls 001 (2015).cbz  Paper Girls 001 (2015)\n"
    end

    it 'needs a folder or an OPDS URL to add a source' do
      expect do
        run('sources', 'add', 'Nothing')
      end.to raise_error(SystemExit).and output(/--folder PATH or --opds URL/).to_stderr
    end

    it 'searches them' do
      expect(run('sources', 'search', 'paper', 'girls')).to eq "Shop: Paper Girls 001 (2015).cbz\n"
    end

    it 'downloads from one' do
      FileUtils.rm_rf File.join(library_path, 'Publishers/Image')

      expect(run('sources', 'download', 'Shop', 'Image/Saga/Saga v01 002 (2012).cbz'))
        .to include 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz'
    end
  end

  describe 'config' do
    it 'prints a setting' do
      expect(run('config', 'publishers')).to eq "Dark Horse\nImage\n"
    end

    it 'prints aliases' do
      expect(run('config', 'publisher_aliases')).to eq "Dark Horse:\n  - Dark Horse Comics\nImage:\n  - Image Comics\n"
    end

    it 'adds and removes list values, sorted' do
      run 'config', 'publishers', 'add', 'BOOM! Studios', 'Archie Comics'
      run 'config', 'publishers', 'remove', 'Dark Horse'

      expect(run('config', 'publishers')).to eq "Archie Comics\nBOOM! Studios\nImage\n"
    end

    it 'adds and removes aliases' do
      run 'config', 'publisher_aliases', 'add', 'Image', 'Image Comics Inc'
      run 'config', 'publisher_aliases', 'remove', 'Dark Horse Comics'

      expect(run('config', 'publisher_aliases')).to eq "Image:\n  - Image Comics\n  - Image Comics Inc\n"
    end

    it 'sets a single value' do
      run 'config', 'organize', 'false'

      expect(run('config', 'organize')).to eq "false\n"
    end
  end
end

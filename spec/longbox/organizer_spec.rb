RSpec.describe Longbox::Organizer do
  let(:data_home) { temporary_folder }

  describe 'a simple library' do
    let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: }

    before { Longbox::Scanner.new(library:).scan }

    def moves dry_run: false
      described_class.new(library:).organize(dry_run:).map { [it.status, it.from.path, it.to.path] }
    end

    it 'plans moves into Publishers/ and Inbox/ series folders without making them' do
      expect(moves(dry_run: true)).to eq [
        [:planned, 'Inbox/Paper Girls 001 (2015).cbz', 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz'],
        [:planned, 'Inbox/saga_003_(2012)_(digital)_[Image].cbz', 'Publishers/Image/saga (2012)/saga 003 (2012).cbz']
      ]
      expect(File.exist?(File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz'))).to be true
    end

    it 'moves files and updates the index' do
      moves

      expect(File.exist?(File.join(library.path, 'Publishers/Image/saga (2012)/saga 003 (2012).cbz'))).to be true
      expect(File.exist?(File.join(library.path, 'Inbox/saga_003_(2012)_(digital)_[Image].cbz'))).to be false
      expect(library.index.find(root: 'main', path: 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz').series)
        .to eq 'Paper Girls'
      expect(library.index.find(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz')).to be_nil
    end

    it 'points Lists and favorites at the moved files' do
      moves
      favorites = YAML.safe_load_file library.state_path('favorites.yml')

      expect(favorites['items'].map { it['path'] }).to eq ['Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz']
    end

    it "keeps the file's extension as written" do
      # File.rename, since FileUtils.mv refuses a change of case alone on a case-insensitive volume
      File.rename File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz'),
                  File.join(library.path, 'Inbox/Paper Girls 001 (2015).CBZ')
      Longbox::Scanner.new(library:).scan

      expect(moves.map(&:last)).to include 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).CBZ'
    end

    it 'keeps when each moved issue was added' do
      added = library.index.find(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz').added
      moves

      expect(library.index.find(root: 'main', path: 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz').added).to eq added
    end

    it 'leaves organized files alone' do
      moves

      expect(moves).to eq []
    end

    it 'skips a destination that exists' do
      FileUtils.mkdir_p File.join(library.path, 'Inbox/Paper Girls (2015)')
      File.write File.join(library.path, 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz'), 'here already'

      expect(moves.first).to eq [:exists, 'Inbox/Paper Girls 001 (2015).cbz',
                                 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz']
      expect(File.exist?(File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz'))).to be true
    end

    it 'names the series folder for the year of its first issue' do
      FileUtils.mv File.join(library.path, 'Publishers/Image/Saga v01 (2012)/Saga v01 010 (2013).cbz'),
                   File.join(library.path, 'Inbox/Saga v01 010 (2013).cbz')
      Longbox::Scanner.new(library:).scan

      expect(moves).to include [:moved, 'Inbox/Saga v01 010 (2013).cbz',
                                'Publishers/Image/Saga v01 (2012)/Saga v01 010 (2013).cbz']
    end

    it "learns an issue's publisher from the folder its series is already in" do
      FileUtils.cp File.join(library.path, 'Publishers/Dark Horse/Hellboy - Seed of Destruction v01 (1994)',
                             'Hellboy - Seed of Destruction v01 001 (1994).cbz'),
                   File.join(library.path, 'Inbox/Hellboy - Seed of Destruction v01 002 (1994).cbz')
      Longbox::Scanner.new(library:).scan

      folder = 'Publishers/Dark Horse/Hellboy - Seed of Destruction v01 (1994)'

      expect(moves).to include [:moved, 'Inbox/Hellboy - Seed of Destruction v01 002 (1994).cbz',
                                "#{folder}/Hellboy - Seed of Destruction v01 002 (1994).cbz"]
    end

    it 'refuses when the library is not kept organized' do
      library.config.organize = false

      expect { moves }.to raise_error Longbox::Error, /organize is off/
    end
  end

  describe 'a split library' do
    let(:folder)  { copy_fixture 'libraries/split' }
    let(:library) { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: }

    before do
      library.config.publishers = ['Image']
      library.config.save
      writer = Longbox::ComicInfoWriter.new path:      File.join(folder, 'laptop/Inbox/Paper Girls 001 (2015).cbz'),
                                            originals: data_home
      writer.write Longbox::ComicInfoEdit.new('Publisher' => 'Image')
      Longbox::Scanner.new(library:).scan
    end

    it 'moves an issue from the Inbox onto the drive' do
      move = described_class.new(library:).organize.first

      expect([move.status, move.to.root, move.to.path])
        .to eq [:moved, 'archive', 'Publishers/Image/Paper Girls (2015)/Paper Girls 001 (2015).cbz']
      expect(File.exist?(File.join(folder,
                                   'drive/Publishers/Image/Paper Girls (2015)/Paper Girls 001 (2015).cbz'))).to be true
    end

    it 'counts a destination as taken when the index has an issue there, even unplugged' do
      taken = File.join folder, 'drive/Publishers/Image/Paper Girls (2015)/Paper Girls 001 (2015).cbz'
      FileUtils.mkdir_p File.dirname(taken)
      FileUtils.cp File.join(folder, 'drive/Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz'), taken
      Longbox::Scanner.new(library:).scan
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')

      statuses = described_class.new(library:).organize.map { [it.from.path, it.status] }

      expect(statuses).to include ['Inbox/Paper Girls 001 (2015).cbz', :exists]
    end

    it 'queues the move while the drive is unplugged' do
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
      move = described_class.new(library:).organize.first

      expect(move.status).to eq :queued
      expect(Longbox::Pending.new(library:).entries.map { it.destination.path })
        .to eq ['Publishers/Image/Paper Girls (2015)/Paper Girls 001 (2015).cbz']
    end
  end
end

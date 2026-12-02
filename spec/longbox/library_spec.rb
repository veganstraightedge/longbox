RSpec.describe Longbox::Library do
  describe 'a simple library' do
    subject(:library) { described_class.new path: fixture_path('libraries/sample') }

    it 'is a library' do
      expect(library.exist?).to be true
    end

    it 'reads its config' do
      expect(library.config.publishers).to eq ['Dark Horse', 'Image']
    end

    it 'has its id' do
      expect(library.id).to eq '7c0e5a1e-1d2b-4c3d-8e4f-5a6b7c8d9e0f'
    end

    it 'has one content root, itself' do
      root = library.content_roots.first

      expect(library.content_roots.size).to eq 1
      expect([root.id, root.path]).to eq ['main', fixture_path('libraries/sample')]
    end

    it 'keeps Inbox and Publishers in it' do
      expect([library.inbox_root.id, library.publishers_root.id]).to eq %w[main main]
    end

    it 'keeps its own state in _longbox/' do
      expected = File.join fixture_path('libraries/sample'), '_longbox/lists/summer.yml'

      expect(library.state_path('lists', 'summer.yml')).to eq expected
    end
  end

  describe 'a split library' do
    subject(:library) { described_class.new path: File.join(folder, 'laptop') }

    let(:folder) { copy_fixture 'libraries/split' }

    it 'resolves content root paths against the metadata root' do
      expected = %w[laptop drive unplugged].map { File.join folder, it }

      expect(library.content_roots.map(&:path)).to eq expected
    end

    it 'knows which content roots are reachable' do
      expect(library.content_roots.map(&:reachable?)).to eq [true, true, false]
    end

    it 'finds a content root by id' do
      expect(library.content_root('archive').path).to eq File.join(folder, 'drive')
    end

    it 'keeps Publishers in the archive' do
      expect(library.publishers_root.id).to eq 'archive'
    end

    describe '#refresh_content_roots' do
      before do
        FileUtils.mkdir_p File.join(folder, 'laptop/_longbox/lists')
        File.write File.join(folder, 'laptop/_longbox/lists/summer.yml'), "name: Summer\nitems: []\n"
        library.refresh_content_roots
      end

      it 'marks each reachable content root other than the metadata root' do
        marker = YAML.safe_load_file File.join(folder, 'drive/_longbox-content.yml')

        expect(marker['library_id']).to eq '0f9e8d7c-6b5a-4f3e-9d2c-1b0a9f8e7d6c'
        expect(marker['root_id']).to eq 'archive'
        expect(marker['created']).to match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/)
      end

      it 'does not mark the metadata root' do
        expect(File.exist?(File.join(folder, 'laptop/_longbox-content.yml'))).to be false
      end

      it 'backs up _longbox.yml and _longbox/ into the content root' do
        backed_up = File.read File.join(folder, 'drive/_longbox-backup/_longbox.yml')
        original  = File.read File.join(folder, 'laptop/_longbox.yml')

        expect(backed_up).to eq original
        expect(File.exist?(File.join(folder, 'drive/_longbox-backup/_longbox/lists/summer.yml'))).to be true
      end

      it 'keeps an existing marker' do
        marker_path = File.join folder, 'drive/_longbox-content.yml'
        File.write marker_path, "library_id: kept\nroot_id: archive\ncreated: '2020-01-01T00:00:00Z'\n"
        library.refresh_content_roots

        expect(YAML.safe_load_file(marker_path)['library_id']).to eq 'kept'
      end

      it 'drops backed up files that are gone from the library' do
        File.delete File.join(folder, 'laptop/_longbox/lists/summer.yml')
        library.refresh_content_roots

        expect(File.exist?(File.join(folder, 'drive/_longbox-backup/_longbox/lists/summer.yml'))).to be false
      end
    end
  end

  describe '#init' do
    let(:folder) { temporary_folder }

    it 'writes _longbox.yml and makes Inbox/ and Publishers/' do
      library = described_class.new path: folder
      library.init

      expect(File.exist?(File.join(folder, '_longbox.yml'))).to be true
      expect(Dir.exist?(File.join(folder, 'Inbox'))).to be true
      expect(Dir.exist?(File.join(folder, 'Publishers'))).to be true
    end

    it 'learns publishers from existing publisher folders' do
      FileUtils.mkdir_p File.join(folder, 'Publishers/Image')
      FileUtils.mkdir_p File.join(folder, 'Publishers/Dark Horse')
      described_class.new(path: folder).init

      expect(described_class.new(path: folder).config.publishers).to eq ['Dark Horse', 'Image']
    end

    it 'leaves an existing library alone' do
      library_path = copy_fixture 'libraries/sample'
      before = File.read File.join(library_path, '_longbox.yml')

      expect { described_class.new(path: library_path).init }.to raise_error Longbox::Error, /already a library/
      expect(File.read(File.join(library_path, '_longbox.yml'))).to eq before
    end
  end

  describe 'a folder that is not a library' do
    it 'is not a library' do
      expect(described_class.new(path: temporary_folder).exist?).to be false
    end
  end
end

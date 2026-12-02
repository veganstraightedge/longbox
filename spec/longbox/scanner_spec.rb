RSpec.describe Longbox::Scanner do
  let(:data_home) { temporary_folder }

  describe 'a simple library' do
    let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: }
    let(:index)   { library.index }

    it 'indexes every comic file' do
      described_class.new(library:).scan

      expect(index.issues.map(&:path)).to eq [
        'Inbox/Paper Girls 001 (2015).cbz',
        'Inbox/saga_003_(2012)_(digital)_[Image].cbz',
        'Publishers/Dark Horse/Hellboy - Seed of Destruction v01 (1994)/Hellboy - Seed of Destruction v01 001 (1994).cbz',
        'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz',
        'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz',
        'Publishers/Image/Saga v01 (2012)/Saga v01 010 (2013).cbz'
      ]
    end

    it 'indexes and removes more files than fit in one batch' do
      stub_const 'Longbox::Scanner::BATCH_SIZE', 2
      described_class.new(library:).scan
      FileUtils.rm_rf File.join(library.path, 'Publishers')
      result = described_class.new(library:).scan

      expect([result.removed, index.issues.size]).to eq [4, 2]
    end

    it 'reports what it added' do
      result = described_class.new(library:).scan

      expect([result.added, result.updated, result.removed]).to eq [6, 0, 0]
    end

    it 'leaves unchanged files alone' do
      described_class.new(library:).scan
      result = described_class.new(library:).scan

      expect([result.added, result.updated, result.removed]).to eq [0, 0, 0]
    end

    it 'updates a file whose size or modified time changed' do
      described_class.new(library:).scan
      FileUtils.cp File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz'),
                   File.join(library.path, 'Inbox/saga_003_(2012)_(digital)_[Image].cbz')
      result = described_class.new(library:).scan

      expect(result.updated).to eq 1
      expect(index.find(root: 'main', path: 'Inbox/saga_003_(2012)_(digital)_[Image].cbz').series).to eq 'Paper Girls'
    end

    it 'keeps when a file was added when it is renamed or moved in its root by another app' do
      described_class.new(library:).scan
      added = index.find(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz').added
      FileUtils.mkdir_p File.join(library.path, 'Elsewhere')
      File.rename File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz'), File.join(library.path, 'Elsewhere/PG 1.cbz')
      described_class.new(library:).scan

      expect(index.find(root: 'main', path: 'Elsewhere/PG 1.cbz').added).to eq added
    end

    it 'removes files that are gone' do
      described_class.new(library:).scan
      File.delete File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz')
      result = described_class.new(library:).scan

      expect(result.removed).to eq 1
      expect(index.issues.size).to eq 5
    end

    it 'saves a cover for each issue beside the index, named by fingerprint' do
      described_class.new(library:).scan
      covers = Dir.children(File.join(library.index_folder, 'covers')).sort

      expect(covers).to eq(index.issues.map { "#{it.fingerprint}.jpg" }.uniq.sort)
    end

    it 'removes the covers of files that are gone, even when not saving covers' do
      described_class.new(library:).scan
      gone = index.find(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz').fingerprint
      File.delete File.join(library.path, 'Inbox/Paper Girls 001 (2015).cbz')
      described_class.new(library:, covers: false).scan
      covers = Dir.children(File.join(library.index_folder, 'covers'))

      expect(covers).not_to include "#{gone}.jpg"
      expect(covers.size).to eq index.issues.map(&:fingerprint).uniq.size
    end

    it 'saves no covers when told not to' do
      described_class.new(library:, covers: false).scan

      expect(Dir.exist?(File.join(library.index_folder, 'covers'))).to be false
    end

    it 'records when it scanned each root' do
      described_class.new(library:).scan

      expect(index.roots.map { it.slice(:id, :path) }).to eq [{ id: 'main', path: library.path }]
    end
  end

  describe 'a split library' do
    let(:folder)  { copy_fixture 'libraries/split' }
    let(:library) { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: }

    it 'indexes each reachable content root' do
      described_class.new(library:).scan

      expect(library.index.issues.map { [it.root, it.path] }).to eq [
        ['archive', 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz'],
        ['main', 'Inbox/Paper Girls 001 (2015).cbz']
      ]
    end

    it 'keeps the issues of a root that is unplugged' do
      described_class.new(library:).scan
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'unplugged-drive')
      result = described_class.new(library:).scan

      expect(result.unreachable).to eq %w[archive offline]
      expect(library.index.issues.map(&:root)).to eq %w[archive main]
    end

    it 'keeps the covers of issues on an unplugged drive' do
      described_class.new(library:).scan
      FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'unplugged-drive')
      described_class.new(library:).scan

      expect(Dir.children(File.join(library.index_folder, 'covers')).size).to eq 2
    end

    it 'marks and backs up the drive' do
      described_class.new(library:).scan

      expect(File.exist?(File.join(folder, 'drive/_longbox-content.yml'))).to be true
      expect(File.exist?(File.join(folder, 'drive/_longbox-backup/_longbox.yml'))).to be true
    end

    it 'skips the backup and marker' do
      described_class.new(library:).scan
      FileUtils.cp File.join(folder, 'laptop/Inbox/Paper Girls 001 (2015).cbz'), File.join(folder, 'drive/_longbox-backup/')
      described_class.new(library:).scan

      expect(library.index.issues.size).to eq 2
    end
  end
end

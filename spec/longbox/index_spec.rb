RSpec.describe Longbox::Index do
  subject(:index) { described_class.new path: File.join(temporary_folder, 'longbox', 'index.sqlite3') }

  let(:root) { Longbox::ContentRoot.new id: 'main', path: fixture_path('libraries/sample') }
  let(:saga) { Longbox::IssueFile.new(root:, path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz').issue }

  it 'makes its folder and tables' do
    expect(File.exist?(index.path)).to be true
    expect(index.issues).to eq []
  end

  it 'saves an issue and reads it back with its id' do
    index.save saga
    saved = index.issues.first

    expect(saved.id).to be_a Integer
    expect(saved.with(id: nil, added: nil)).to eq saga
  end

  describe 'shared by a server and a scan' do
    it 'opens in WAL journal mode with a 5-second busy timeout' do
      database = SQLite3::Database.new index.path

      expect(database.get_first_value('PRAGMA journal_mode')).to eq 'wal'
      expect(index.busy_timeout).to eq 5_000
    end

    it "reads while another connection's scan is writing" do
      index.save saga
      writer = described_class.new path: index.path
      reader = described_class.new path: index.path

      writer.transaction do
        writer.save saga.with(path: 'Elsewhere/Saga.cbz')

        expect(reader.issues.map(&:path)).to eq [saga.path]
      end

      expect(reader.issues.map(&:path)).to eq ['Elsewhere/Saga.cbz', saga.path]
    end
  end

  describe 'when each issue was added' do
    it 'is when it was first saved' do
      before_saving = Time.now.to_f
      index.save saga

      expect(index.issues.first.added).to be_between(before_saving, Time.now.to_f)
    end

    it 'is kept when the issue is saved again' do
      index.save saga.with(added: 1_000.0)
      index.save saga.with(title: 'Retitled', added: 2_000.0)

      expect(index.issues.first.added).to eq 1_000.0
    end

    it 'is filled from the modified time in an index made before it was kept' do
      old_path = File.join temporary_folder, 'old.sqlite3'
      old      = SQLite3::Database.new old_path
      old.execute_batch described_class::SCHEMA.sub('mtime REAL NOT NULL, added REAL,', 'mtime REAL NOT NULL,')
      old.execute 'INSERT INTO issues (root, path, size, mtime, fingerprint, format, metadata_source) ' \
                  "VALUES ('main', 'a.cbz', 1, 123.5, 'ab', 'cbz', 'filename')"
      old.close

      expect(described_class.new(path: old_path).issues.first.added).to eq 123.5
    end
  end

  it 'replaces an issue at the same root and path' do
    index.save saga
    first_id = index.issues.first.id
    index.save saga.with(title: 'Retitled')

    expect(index.issues.map(&:title)).to eq ['Retitled']
    expect(index.issues.first.id).to eq first_id
  end

  it 'finds an issue by root and path' do
    index.save saga

    expect(index.find(root: 'main', path: saga.path).series).to eq 'Saga'
    expect(index.find(root: 'main', path: 'missing.cbz')).to be_nil
  end

  it 'deletes an issue' do
    index.save saga
    index.delete root: 'main', path: saga.path

    expect(index.issues).to eq []
  end

  it "lists a root's files with their size, modified time, fingerprint and when they were added" do
    index.save saga.with(added: 1_000.0)

    expect(index.files(root: 'main')).to eq(
      saga.path => { added: 1_000.0, fingerprint: saga.fingerprint, mtime: saga.mtime, size: saga.size }
    )
    expect(index.files(root: 'archive')).to eq({})
  end

  it 'searches the full text of saved issues' do
    index.save saga

    expect(index.full_text_ids('vaughan')).to eq [index.issues.first.id]
    expect(index.full_text_ids('hellboy')).to eq []
  end

  it 'keeps full text in step with replaced and deleted issues' do
    index.save saga
    index.save saga.with(writer: 'Someone Else')

    expect(index.full_text_ids('vaughan')).to eq []

    index.delete root: 'main', path: saga.path

    expect(index.full_text_ids('someone')).to eq []
  end

  it 'records when a root was scanned' do
    index.scanned root: 'main', path: '/comics', at: '2026-12-02T00:00:00Z'

    expect(index.roots).to eq [{ id: 'main', last_scanned: '2026-12-02T00:00:00Z', path: '/comics' }]
  end
end

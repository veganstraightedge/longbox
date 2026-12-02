RSpec.describe Longbox::IssueFile do
  let(:root)    { Longbox::ContentRoot.new id: 'main', path: fixture_path('libraries/sample') }
  let(:cleaner) { Longbox::Library.new(path: fixture_path('libraries/sample')).filename_cleaner }

  def issue_at(path) = described_class.new(root:, path:, cleaner:).issue

  describe 'a comic with ComicInfo.xml' do
    subject(:issue) { issue_at 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

    it 'reads its details from ComicInfo.xml' do
      expect(issue.to_h.slice(:metadata_source, :series, :number, :volume, :year, :month, :title, :publisher)).to eq(
        metadata_source: 'comicinfo', series: 'Saga', number: '1', volume: 1, year: 2012, month: 3,
        title: 'Chapter One', publisher: 'Image'
      )
    end

    it 'reads its creators and the rest' do
      expect(issue.to_h.slice(:writer, :penciller, :inker, :genre, :characters, :story_arc, :manga, :age_rating,
                              :page_count))
        .to eq(writer: 'Brian K. Vaughan', penciller: 'Fiona Staples', inker: nil, genre: 'Science Fiction, Fantasy',
               characters: 'Alana, Marko, Hazel', story_arc: 'Chapter One', manga: 'No', age_rating: 'Mature 17+',
               page_count: 2)
    end

    it 'reads its metadata ids from its web links' do
      expect(issue.to_h.slice(:metron, :comic_vine, :gcd)).to eq(metron: 'saga-2012-1', comic_vine: '338424', gcd: '1103513')
    end

    it 'records the file' do
      file = fixture_path 'libraries/sample/Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz'

      expect(issue.root).to eq 'main'
      expect(issue.path).to eq 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz'
      expect(issue.size).to eq File.size(file)
      expect(issue.mtime).to eq File.mtime(file).to_f
      expect(issue.fingerprint).to eq Longbox::Fingerprint.new(file).to_s
      expect(issue.format).to eq 'cbz'
    end
  end

  describe 'a comic without ComicInfo.xml' do
    let(:hellboy) do
      'Publishers/Dark Horse/Hellboy - Seed of Destruction v01 (1994)/Hellboy - Seed of Destruction v01 001 (1994).cbz'
    end

    it 'reads series, volume, number and year from its file name' do
      issue = issue_at hellboy

      expect(issue.to_h.slice(:metadata_source, :series, :volume, :number, :year)).to eq(
        metadata_source: 'filename', series: 'Hellboy - Seed of Destruction', volume: 1, number: '1', year: 1994
      )
    end

    it 'reads its publisher from its publisher folder' do
      expect(issue_at(hellboy).publisher).to eq 'Dark Horse'
    end

    it 'reads its publisher from brackets in its file name' do
      issue = issue_at 'Inbox/saga_003_(2012)_(digital)_[Image].cbz'
      found = issue.to_h.slice(:series, :number, :year, :publisher)

      expect(found).to eq(series: 'saga', number: '3', year: 2012, publisher: 'Image')
    end

    it 'has no metadata ids' do
      issue = issue_at 'Inbox/saga_003_(2012)_(digital)_[Image].cbz'

      expect([issue.metron, issue.comic_vine, issue.gcd]).to eq [nil, nil, nil]
    end
  end

  describe 'a comic with @Tags in its file name' do
    it 'keeps them as its tags, space-separated' do
      folder = temporary_folder
      FileUtils.cp fixture_path('archives/with_comicinfo.cbz'), File.join(folder, 'Saga v01 004 (2012) @Adult @Mature.cbz')
      tagged_root = Longbox::ContentRoot.new id: 'main', path: folder

      issue = described_class.new(root: tagged_root, path: 'Saga v01 004 (2012) @Adult @Mature.cbz', cleaner:).issue

      expect(issue.tags).to eq '@Adult @Mature'
    end

    it 'has no tags without any' do
      expect(issue_at('Inbox/Paper Girls 001 (2015).cbz').tags).to be_nil
    end
  end

  describe 'a comic whose ComicInfo.xml leaves things out' do
    it 'fills them from its file name' do
      issue = issue_at 'Inbox/Paper Girls 001 (2015).cbz'

      expect(issue.to_h.slice(:metadata_source, :series, :publisher, :cover_artist)).to eq(
        metadata_source: 'comicinfo', series: 'Paper Girls', publisher: nil, cover_artist: 'Cliff Chiang'
      )
    end
  end
end

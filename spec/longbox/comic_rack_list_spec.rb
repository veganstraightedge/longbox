RSpec.describe Longbox::ComicRackList do
  subject(:comic_rack) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/lightning'), data_home: temporary_folder }
  let(:jla)     { 'Publishers/DC Comics/Justice League of America v02 (2006)/Justice League of America v02 008 (2007).cbz' }
  let(:jsa)     do
    'Publishers/DC Comics/Justice Society of America v03 (2007)/Justice Society of America v03 005 (2007).cbz'
  end

  before { Longbox::Scanner.new(library:, covers: false).scan }

  describe '#import' do
    let(:imported) { comic_rack.import fixture_path('cbl/lightning-saga.cbl') }

    it 'makes a List named as the reading list, with every book in order' do
      expect(imported.list.name).to eq '[DC Comics] Lightning Saga (WEB-CBRO)'
      expect(imported.list.items.size).to eq 6
    end

    it 'resolves books by their Comic Vine id' do
      expect(imported.list.items.first.path).to eq jla
    end

    it 'resolves books by series and number, preferring the one from the same year' do
      expect(imported.list.items[1].path).to eq jsa
    end

    it 'keeps the books it cannot find as missing references, and reports them' do
      missing = imported.list.items[2..]

      expect(missing.map(&:comic_vine)).to eq %w[109605 110060 110767 111489]
      expect(missing.map(&:root)).to eq [nil, nil, nil, nil]
      expect(imported.unresolved.map(&:to_s)).to eq [
        'Justice League of America #9 (2007)', 'Justice Society of America #6 (2007)',
        'Justice League of America #10 (2007)', 'Justice Society of America #7 (2007)'
      ]
    end

    it 'takes a name' do
      list = comic_rack.import(fixture_path('cbl/lightning-saga.cbl'), name: 'Lightning').list

      expect(Longbox::ReadingLists.new(library:).find('Lightning').items.size).to eq list.items.size
    end

    it 'reads a reading list with many books' do
      expect(comic_rack.import(fixture_path('cbl/extreme-sacrifice.cbl')).list.items.size).to eq 20
    end

    it 'refuses a file that is not a ComicRack reading list' do
      expect do
        comic_rack.import fixture_path('opds-catalog/root.xml')
      end.to raise_error Longbox::Error, /not a ComicRack reading list/
    end
  end

  describe '#export' do
    it 'writes each issue as a Book with its series, number, volume year, year and Comic Vine id' do
      list = Longbox::ReadingLists.new(library:).create 'Two'
      [jsa, jla].each { list.add library.index.find(root: 'main', path: it).reference }
      list.save
      path = File.join temporary_folder, 'two.cbl'

      comic_rack.export list, path
      document = Nokogiri::XML File.read(path)
      books    = document.xpath('/ReadingList/Books/Book').map { it.attributes.transform_values(&:value) }

      expect(document.at_xpath('/ReadingList/Name').text).to eq 'Two'
      expect(books).to eq [
        { 'Series' => 'Justice Society of America', 'Number' => '5', 'Volume' => '2007', 'Year' => '2007' },
        { 'Series' => 'Justice League of America', 'Number' => '8', 'Volume' => '2007', 'Year' => '2007' }
      ]
      expect(document.at_xpath('/ReadingList/Books/Book[2]/Database').attributes.transform_values(&:value))
        .to eq('Name' => 'cv', 'Issue' => '108582')
    end

    it 'reads back as the same List' do
      imported = comic_rack.import fixture_path('cbl/lightning-saga.cbl')
      path     = File.join temporary_folder, 'lightning.cbl'
      comic_rack.export imported.list, path

      again = comic_rack.import path, name: 'Again'

      expect(again.list.items.first(2).map(&:path)).to eq [jla, jsa]
    end
  end
end

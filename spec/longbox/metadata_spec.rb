RSpec.describe Longbox::Metadata do
  subject(:metadata) { described_class.new library:, local: }

  let(:folder)  { copy_fixture 'libraries/split' }
  let(:library) { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: temporary_folder }
  let(:local)   { ComicInfo::Local.new root: fixture_path('comicinfo-local') }
  let(:saga)    { library.index.find root: 'archive', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }
  let(:file)    { File.join folder, 'drive', saga.path }

  before { Longbox::Scanner.new(library:).scan }

  it 'finds matches in the saved responses' do
    expect(metadata.matches(saga).map { [it.id, it.heading] }).to eq [['metron-31660', 'Saga (2012) #1']]
  end

  it 'finds nothing for an issue with no number' do
    paper_girls = library.index.find(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz').with(number: nil)

    expect(metadata.matches(paper_girls)).to eq []
  end

  it "fills the issue's blanks from a match, keeping what it has" do
    results = metadata.apply saga, match_id: 'metron-31660'
    info    = ComicBook.new(file).info

    expect(results.map(&:status)).to eq [:applied]
    expect([info.editor, info.title, info.summary]).to eq ['Eric Stephenson', 'Chapter One',
                                                           'Two soldiers from opposite sides of a war fall in love.']
  end

  it 'queues the edit while the drive is unplugged' do
    FileUtils.mv File.join(folder, 'drive'), File.join(folder, 'drive-away')
    results = metadata.apply saga, match_id: 'metron-31660'

    expect(results.map(&:status)).to eq [:waiting]
    expect(Longbox::Pending.new(library:).entries.first.changes).to include('Editor' => 'Eric Stephenson')
  end

  it 'refuses a match it has not saved' do
    expect { metadata.apply saga, match_id: 'metron-1' }.to raise_error Longbox::Error, /metron-1/
  end
end

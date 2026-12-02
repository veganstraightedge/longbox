RSpec.describe Longbox::InboxCleaner do
  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:inbox)   { File.join library.path, 'Inbox' }

  def renames(dry_run: false) = described_class.new(library:).clean(dry_run:).map { [it.status, it.from, it.to] }

  it 'plans clean names for the comics in the Inbox, with the library rules' do
    expect(renames(dry_run: true)).to eq [
      [:planned, 'Inbox/saga_003_(2012)_(digital)_[Image].cbz', 'Inbox/saga [Image] 003 (2012).cbz']
    ]
    expect(File.exist?(File.join(inbox, 'saga_003_(2012)_(digital)_[Image].cbz'))).to be true
  end

  it 'renames them' do
    renames

    expect(Dir.children(inbox).sort).to eq ['Paper Girls 001 (2015).cbz', 'notes.txt', 'saga [Image] 003 (2012).cbz']
  end

  it 'points favorites at the renamed files' do
    favorites = Longbox::Favorites.new(library:)
    favorites.add Longbox::Reference.new(root: 'main', path: 'Inbox/saga_003_(2012)_(digital)_[Image].cbz')
    favorites.save
    renames

    expect(Longbox::Favorites.new(library:).items.map(&:path)).to include 'Inbox/saga [Image] 003 (2012).cbz'
  end

  it 'cleans comics in folders inside the Inbox' do
    FileUtils.mkdir_p File.join(inbox, 'Saga')
    FileUtils.mv File.join(inbox, 'saga_003_(2012)_(digital)_[Image].cbz'), File.join(inbox, 'Saga', 'Saga_004_(2012).cbz')

    expect(renames).to include [:renamed, 'Inbox/Saga/Saga_004_(2012).cbz', 'Inbox/Saga/Saga 004 (2012).cbz']
  end

  it 'skips a name that is taken' do
    FileUtils.touch File.join(inbox, 'saga [Image] 003 (2012).cbz')

    expect(renames).to eq [[:exists, 'Inbox/saga_003_(2012)_(digital)_[Image].cbz', 'Inbox/saga [Image] 003 (2012).cbz']]
  end

  it 'skips files that would get the same name' do
    FileUtils.cp File.join(inbox, 'saga_003_(2012)_(digital)_[Image].cbz'), File.join(inbox, 'saga 003 (2012) [Image].cbz')

    expect(renames.map(&:first)).to eq %i[duplicate duplicate]
  end
end

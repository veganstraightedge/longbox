RSpec.describe Longbox::Favorites do
  subject(:favorites) { described_class.new library: }

  let(:library)     { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:paper_girls) { Longbox::Reference.new root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz' }
  let(:saga)        { Longbox::Reference.new root: 'main', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

  def saved = YAML.safe_load_file(library.state_path('favorites.yml'))

  it 'reads the favorites' do
    expect(favorites.items).to eq [paper_girls]
  end

  it 'adds a favorite once' do
    favorites.add saga
    favorites.add saga
    favorites.save

    expect(saved['items'].map { it['path'] }).to eq [paper_girls.path, saga.path]
  end

  it 'removes a favorite' do
    favorites.remove paper_girls
    favorites.save

    expect(saved['items']).to eq []
  end

  it 'is empty without a file' do
    File.delete library.state_path('favorites.yml')

    expect(favorites.items).to eq []
  end
end

RSpec.describe Longbox::ReferenceUpdater do
  subject(:updater) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  def saved(*path) = YAML.safe_load_file library.state_path(*path)

  it 'points Lists and favorites at the moved issue' do
    from = Longbox::Reference.new root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz'
    to   = Longbox::Reference.new root: 'main', path: 'Inbox/Paper Girls (2015)/Paper Girls 001 (2015).cbz', size: 1

    updater.moved(from:, to:)

    expect(saved('lists', 'summer-reading.yml')['items'][1]).to eq to.to_yaml
    expect(saved('favorites.yml')['items']).to eq [to.to_yaml]
  end

  it 'points progress at the moved issue' do
    from = Longbox::Reference.new metron: 'saga-2012-2'
    to   = Longbox::Reference.new root: 'archive', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz',
                                  metron: 'saga-2012-2'

    updater.moved(from:, to:)

    expect(saved('progress', 'saga.yml')['issues'].map { it['ref'] }).to eq [
      { 'root' => 'main', 'path' => 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz', 'metron' => 'saga-2012-1' },
      to.to_yaml
    ]
  end

  it 'leaves files that point elsewhere alone' do
    before = File.read library.state_path('favorites.yml')
    updater.moved from: Longbox::Reference.new(root: 'main', path: 'elsewhere.cbz'), to: Longbox::Reference.new(path: 'x')

    expect(File.read(library.state_path('favorites.yml'))).to eq before
  end
end

RSpec.describe Longbox::SmartLists do
  subject(:smart_lists) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  def saved(slug) = YAML.safe_load_file library.state_path('smart-lists', "#{slug}.yml")

  it 'reads the smart lists' do
    expect(smart_lists.all.map { [it.name, it.query] }).to eq [['Unread Image', 'publisher:Image read:no']]
  end

  it 'finds the issues a smart list matches' do
    Longbox::Scanner.new(library:).scan

    expect(smart_lists.find('Unread Image').issues.map(&:file_name)).to eq [
      'saga_003_(2012)_(digital)_[Image].cbz',
      'Saga v01 002 (2012).cbz',
      'Saga v01 010 (2013).cbz'
    ]
  end

  it 'creates a smart list' do
    smart_lists.create 'Vaughan', query: 'writer:vaughan'

    expect(saved('vaughan').slice('name', 'query')).to eq('name' => 'Vaughan', 'query' => 'writer:vaughan')
  end

  it 'refuses a query it cannot read' do
    expect { smart_lists.create 'Bad', query: 'colour:red' }.to raise_error Longbox::Error, /Unknown search field/
  end

  it 'deletes a smart list' do
    smart_lists.find('unread-image').delete

    expect(smart_lists.all).to eq []
  end
end

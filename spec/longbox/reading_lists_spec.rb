RSpec.describe Longbox::ReadingLists do
  subject(:lists) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  def saved(slug) = YAML.safe_load_file library.state_path('lists', "#{slug}.yml")

  it 'lists the Lists by name' do
    lists.create 'Annual Reading'

    expect(lists.all.map(&:name)).to eq ['Annual Reading', 'Summer Reading']
  end

  it 'reads a List and its items in order' do
    list = lists.find 'Summer Reading'

    expect(list.items.map(&:path)).to eq [
      'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz',
      'Inbox/Paper Girls 001 (2015).cbz',
      'Inbox/Gone 001 (2020).cbz'
    ]
    expect([list.created, list.updated]).to eq %w[2026-06-01T00:00:00Z 2026-06-02T00:00:00Z]
  end

  it 'finds a List by name ignoring case, or by slug' do
    expect(lists.find('summer reading').slug).to eq 'summer-reading'
    expect(lists.find('summer-reading').name).to eq 'Summer Reading'
    expect(lists.find('Winter')).to be_nil
  end

  it 'creates a List in a file named for it' do
    lists.create 'Pokémon!'

    expect(saved('pokemon').slice('name', 'items')).to eq('name' => 'Pokémon!', 'items' => [])
    expect(saved('pokemon')['created']).to eq saved('pokemon')['updated']
  end

  it 'gives a List whose slug is taken a numbered file' do
    lists.create 'Summer: Reading'

    expect(saved('summer-reading-2')['name']).to eq 'Summer: Reading'
  end

  it 'refuses a second List with the same name' do
    expect { lists.create 'summer reading' }.to raise_error Longbox::Error, /already a List named Summer Reading/
  end

  it 'adds an item, allowing the same issue twice' do
    list = lists.find 'Summer Reading'
    list.add Longbox::Reference.new(root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz')
    list.save

    expect(saved('summer-reading')['items'].map { it['path'] }.count('Inbox/Paper Girls 001 (2015).cbz')).to eq 2
  end

  it 'removes an item at an index' do
    list = lists.find 'Summer Reading'
    list.remove 0
    list.save

    expect(saved('summer-reading')['items'].first['path']).to eq 'Inbox/Paper Girls 001 (2015).cbz'
  end

  it 'moves an item' do
    list = lists.find 'Summer Reading'
    list.move 2, 0
    list.save

    expect(saved('summer-reading')['items'].map { it['path'] }).to eq [
      'Inbox/Gone 001 (2020).cbz',
      'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz',
      'Inbox/Paper Girls 001 (2015).cbz'
    ]
  end

  it 'refuses an index out of range' do
    list = lists.find 'Summer Reading'

    expect { list.remove 3 }.to raise_error Longbox::Error, /No item 3/
    expect { list.move 0, 5 }.to raise_error Longbox::Error, /No item 5/
  end

  it 'keeps keys it does not know and restamps updated' do
    list = lists.find 'Summer Reading'
    list.save

    expect(saved('summer-reading')['color']).to eq 'orange'
    expect(saved('summer-reading')['updated']).not_to eq '2026-06-02T00:00:00Z'
    expect(saved('summer-reading')['created']).to eq '2026-06-01T00:00:00Z'
  end

  it 'deletes a List' do
    lists.find('Summer Reading').delete

    expect(lists.all).to eq []
  end
end

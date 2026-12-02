RSpec.describe Longbox::Catalog do
  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:issues)  { Longbox::Search.new(library:).issues '' }

  before { Longbox::Scanner.new(library:).scan }

  it 'lists publishers with their issue counts' do
    expect(described_class.new(issues).publishers.map(&:to_h)).to eq [
      { issue_count: 1, name: nil },
      { issue_count: 1, name: 'Dark Horse' },
      { issue_count: 4, name: 'Image' }
    ]
  end

  it 'lists series by publisher, series and volume, with the year of their first issue' do
    expect(described_class.new(issues).series.map(&:to_h)).to eq [
      { issue_count: 1, name: 'Paper Girls', publisher: nil, volume: nil, year: 2015 },
      { issue_count: 1, name: 'Hellboy - Seed of Destruction', publisher: 'Dark Horse', volume: 1, year: 1994 },
      { issue_count: 1, name: 'saga', publisher: 'Image', volume: nil, year: 2012 },
      { issue_count: 3, name: 'Saga', publisher: 'Image', volume: 1, year: 2012 }
    ]
  end
end

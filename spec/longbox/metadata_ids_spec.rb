RSpec.describe Longbox::MetadataIds do
  it 'finds Metron, Comic Vine and GCD issue ids in web links' do
    links = %w[
      https://metron.cloud/issue/saga-2012-1/
      https://comicvine.gamespot.com/saga-1/4000-338424/
      https://www.comics.org/issue/1103513/
    ]

    expect(described_class.new(links).to_h).to eq(comic_vine: '338424', gcd: '1103513', metron: 'saga-2012-1')
  end

  it 'reads links without a scheme or a trailing slash' do
    links = %w[metron.cloud/issue/saga-2012-1 comics.org/issue/1103513]

    expect(described_class.new(links).to_h).to eq(gcd: '1103513', metron: 'saga-2012-1')
  end

  it 'ignores other pages' do
    links = %w[https://metron.cloud/series/saga-2012/ https://example.org/issue/1/ https://comicvine.gamespot.com/saga/4050-1/]

    expect(described_class.new(links).to_h).to eq({})
  end
end

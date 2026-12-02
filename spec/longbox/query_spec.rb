RSpec.describe Longbox::Query do
  def terms(text) = described_class.new(text).terms.map { it.to_h.slice(:field, :value) }

  describe 'exact terms' do
    def exact(text) = described_class.new(text).terms.map(&:to_h)

    it 'reads field:=value and field:="quoted value"' do
      expect(exact('series:=Saga writer:="Brian K. Vaughan"')).to eq [
        { exact: true, field: 'series', value: 'Saga' },
        { exact: true, field: 'writer', value: 'Brian K. Vaughan' }
      ]
    end

    it 'reads field:= and field:="" as no value' do
      expect(exact('title:= imprint:=""')).to eq [
        { exact: true, field: 'title', value: '' },
        { exact: true, field: 'imprint', value: '' }
      ]
    end

    it 'reads read:= and missing:= as read: and missing:' do
      expect(exact('read:=no missing:=metadata')).to eq [
        { exact: false, field: 'read', value: 'no' },
        { exact: false, field: 'missing', value: 'metadata' }
      ]
    end

    it 'reads other terms as not exact' do
      expect(exact('series:saga hellboy').map { it[:exact] }).to eq [false, false]
    end
  end

  it 'reads bare terms' do
    expect(terms('saga vaughan')).to eq [{ field: nil, value: 'saga' }, { field: nil, value: 'vaughan' }]
  end

  it 'reads field terms' do
    expect(terms('publisher:Image year:2012')).to eq [{ field: 'publisher', value: 'Image' },
                                                      { field: 'year', value: '2012' }]
  end

  it 'reads quoted values' do
    expect(terms('writer:"Kelly Sue" "paper girls"')).to eq [
      { field: 'writer', value: 'Kelly Sue' },
      { field: nil, value: 'paper girls' }
    ]
  end

  it 'lowercases field names' do
    expect(terms('Publisher:Image')).to eq [{ field: 'publisher', value: 'Image' }]
  end

  it 'keeps apostrophes' do
    expect(terms("writer:O'Neil")).to eq [{ field: 'writer', value: "O'Neil" }]
  end

  it 'reads a word as a field term only when the text before its first colon is letters' do
    expect(terms('12:30 v2:x')).to eq [{ field: nil, value: '12:30' }, { field: nil, value: 'v2:x' }]
  end

  it 'joins several arguments' do
    expect(described_class.new(['publisher:Image', 'saga']).terms.size).to eq 2
  end

  it 'is empty for blank text' do
    expect(terms('   ')).to eq []
  end

  it 'refuses an unknown field' do
    expect { described_class.new('colour:red').terms }.to raise_error Longbox::Error, /Unknown search field: colour/
  end

  it 'refuses read: other than yes or no' do
    expect { described_class.new('read:maybe').terms }.to raise_error Longbox::Error, /read: is yes or no/
  end

  it 'refuses missing: other than metadata' do
    expect { described_class.new('missing:covers').terms }.to raise_error Longbox::Error, /missing: is metadata/
  end
end

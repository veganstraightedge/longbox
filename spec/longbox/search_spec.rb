RSpec.describe Longbox::Search do
  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  before { Longbox::Scanner.new(library:).scan }

  def found(query) = described_class.new(library:).issues(query).map(&:file_name)

  it 'finds everything for an empty query, sorted by publisher, series, volume, number and path' do
    expect(found('')).to eq [
      'Paper Girls 001 (2015).cbz',
      'Hellboy - Seed of Destruction v01 001 (1994).cbz',
      'saga_003_(2012)_(digital)_[Image].cbz',
      'Saga v01 001 (2012).cbz',
      'Saga v01 002 (2012).cbz',
      'Saga v01 010 (2013).cbz'
    ]
  end

  it 'finds a bare term in any full-text column' do
    expect(found('vaughan')).to eq ['Paper Girls 001 (2015).cbz', 'Saga v01 001 (2012).cbz', 'Saga v01 002 (2012).cbz',
                                    'Saga v01 010 (2013).cbz']
  end

  it 'finds bare words by their start' do
    expect(found('hell')).to eq ['Hellboy - Seed of Destruction v01 001 (1994).cbz']
  end

  it 'needs every term to match' do
    expect(found('vaughan paper')).to eq ['Paper Girls 001 (2015).cbz']
  end

  it 'matches text fields as substrings, ignoring case' do
    expect(found('series:SAG')).to eq ['saga_003_(2012)_(digital)_[Image].cbz', 'Saga v01 001 (2012).cbz',
                                       'Saga v01 002 (2012).cbz', 'Saga v01 010 (2013).cbz']
  end

  it 'matches quoted values' do
    expect(found('writer:"K. Vaughan" title:"chapter t"')).to eq ['Saga v01 002 (2012).cbz', 'Saga v01 010 (2013).cbz']
  end

  it 'matches year, number and volume exactly' do
    expect(found('year:2012 number:1')).to eq ['Saga v01 001 (2012).cbz']
    expect(found('volume:1 publisher:dark')).to eq ['Hellboy - Seed of Destruction v01 001 (1994).cbz']
  end

  it 'matches any artist' do
    expect(found('artist:chiang')).to eq ['Paper Girls 001 (2015).cbz']
    expect(found('artist:staples number:2')).to eq ['Saga v01 002 (2012).cbz']
  end

  it 'matches characters, arcs, genres, formats and paths' do
    expect(found('character:hazel arc:"chapter one" genre:fantasy format:cbz path:"v01 001" series:saga'))
      .to eq ['Saga v01 001 (2012).cbz']
  end

  it 'finds issues missing metadata' do
    expect(found('missing:metadata')).to eq ['Hellboy - Seed of Destruction v01 001 (1994).cbz',
                                             'saga_003_(2012)_(digital)_[Image].cbz']
  end

  it 'finds read and unread issues from reading progress' do
    expect(found('read:yes')).to eq ['Saga v01 001 (2012).cbz']
    expect(found('read:no series:saga volume:1')).to eq ['Saga v01 002 (2012).cbz', 'Saga v01 010 (2013).cbz']
  end

  it 'matches % and _ in field values literally' do
    expect(found('series:%')).to eq []
    expect(found('path:saga_003')).to eq ['saga_003_(2012)_(digital)_[Image].cbz']
    expect(found('path:saga_00_')).to eq []
  end

  describe 'exact matches' do
    it 'matches the whole value, ignoring case' do
      expect(found('series:=saga number:=1')).to eq ['Saga v01 001 (2012).cbz']
      expect(found('series:=sag')).to eq []
    end

    it 'matches a quoted value' do
      expect(found('title:="chapter two"')).to eq ['Saga v01 002 (2012).cbz']
    end

    it 'finds issues with no value' do
      expect(found('title:="" series:=saga')).to eq ['saga_003_(2012)_(digital)_[Image].cbz']
      expect(found('publisher:=')).to eq ['Paper Girls 001 (2015).cbz']
    end

    it 'matches any artist' do
      expect(found('artist:="cliff chiang"')).to eq ['Paper Girls 001 (2015).cbz']
    end

    it 'matches year, volume and number as without =' do
      expect(found('year:=2015')).to eq found('year:2015')
      expect(found('volume:=')).to eq ['Paper Girls 001 (2015).cbz', 'saga_003_(2012)_(digital)_[Image].cbz']
    end
  end

  it 'finds nothing when nothing matches' do
    expect(found('series:batman')).to eq []
  end
end

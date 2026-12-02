RSpec.describe Longbox::FilenameDetails do
  let(:cleaner) do
    ComicInfo::FilenameCleaner.new tags: ['(digital)'], publishers: ['Image'], publisher_aliases: { 'Image' => ['Image Comics'] }
  end

  def details(filename) = described_class.new(filename, cleaner:).to_h

  it 'reads a canonical file name' do
    expect(details('Saga v01 001 (2012).cbz')).to eq(number: '1', publisher: nil, series: 'Saga', volume: 1, year: 2012)
  end

  it 'reads a series with no volume' do
    expect(details('Paper Girls 010 (2015).cbz')).to include(number: '10', series: 'Paper Girls', volume: nil, year: 2015)
  end

  it 'puts a trailing The back in front' do
    expect(details('Sandman, The v02 001 (1989).cbz')[:series]).to eq 'The Sandman'
  end

  it 'cleans a messy download name with the rules, reading its publisher' do
    expect(details('saga_003_(2012)_(digital)_(Image Comics).cbz')).to eq(number: '3', publisher: 'Image', series: 'saga',
                                                                          volume: nil, year: 2012)
  end

  it 'reads a #number' do
    expect(details('Hellboy #12.cbr')).to include(number: '12', series: 'Hellboy')
  end

  it 'leaves out what it cannot find' do
    expect(details('Untitled.pdf')).to eq(number: nil, publisher: nil, series: 'Untitled', volume: nil, year: nil)
  end
end

RSpec.describe Longbox::PublisherLearner do
  subject(:learner) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  before { Longbox::Scanner.new(library:).scan }

  it "learns a series folder's publisher from Publishers/<Publisher>/<Series folder>/" do
    expect(learner.publisher(series_folder: 'Hellboy - Seed of Destruction v01 (1994)',
                             file_name:     'x.cbz')).to eq 'Dark Horse'
  end

  it 'matches the series folder ignoring case' do
    expect(learner.publisher(series_folder: 'saga v01 (2012)', file_name: 'x.cbz')).to eq 'Image'
  end

  it 'finds a known publisher named as words in the file name' do
    expect(learner.publisher(series_folder: 'Paper Girls (2015)', file_name: 'Paper Girls 002 (2015) Dark Horse.cbz'))
      .to eq 'Dark Horse'
  end

  it 'finds an alias in the file name, as its canonical name' do
    expect(learner.publisher(series_folder: 'Paper Girls (2015)', file_name: 'Paper Girls 002 (Image Comics).cbz'))
      .to eq 'Image'
  end

  it 'ignores a publisher name inside a longer word' do
    expect(learner.publisher(series_folder: 'Imagine (2020)', file_name: 'Imagine 001 (2020).cbz')).to be_nil
  end
end

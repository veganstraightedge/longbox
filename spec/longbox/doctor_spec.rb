RSpec.describe Longbox::Doctor do
  subject(:report) do
    Longbox::Scanner.new(library:).scan
    described_class.new(library:).report
  end

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }

  it 'finds duplicates by fingerprint and size' do
    expect(report.duplicates.map { it.map(&:file_name) }).to eq [
      ['saga_003_(2012)_(digital)_[Image].cbz', 'Hellboy - Seed of Destruction v01 001 (1994).cbz']
    ]
  end

  it 'finds issues without ComicInfo.xml' do
    expect(report.missing_metadata.map(&:file_name)).to eq ['saga_003_(2012)_(digital)_[Image].cbz',
                                                            'Hellboy - Seed of Destruction v01 001 (1994).cbz']
  end

  it 'finds files that are not .cbz' do
    FileUtils.cp fixture_path('archives/with_comicinfo.cbt'), File.join(library.path, 'Inbox')

    expect(report.not_cbz.map(&:file_name)).to eq ['with_comicinfo.cbt']
  end

  it 'finds archives it cannot read when it looks deep' do
    File.write File.join(library.path, 'Inbox/Broken 001 (2020).cbz'), 'not a zip file'
    Longbox::Scanner.new(library:).scan
    deep_report = described_class.new(library:).report deep: true

    expect(deep_report.unreadable.map(&:file_name)).to eq ['Broken 001 (2020).cbz']
  end

  it 'opens no archives unless it looks deep' do
    File.write File.join(library.path, 'Inbox/Broken 001 (2020).cbz'), 'not a zip file'

    expect(report.unreadable).to be_nil
  end

  it 'suggests tags to clean from Inbox file names' do
    FileUtils.touch File.join(library.path, 'Inbox/Saga 004 (2012) (Scanner-Group) [Image] {HD} (of 6) (2 covers).cbz')

    expect(report.suggested_tags).to eq ['(Scanner-Group)', '[Image]', '{HD}']
  end
end

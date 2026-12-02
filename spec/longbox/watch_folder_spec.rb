RSpec.describe Longbox::WatchFolder do
  let(:library)  { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:folder)   { temporary_folder }
  let(:watcher)  { described_class.new library:, folder: }
  let(:download) { File.join folder, 'Saga v01 002 (2012).cbz' }

  before { FileUtils.rm_rf File.join(library.path, 'Publishers/Image') }

  def arrive(path = download) = FileUtils.cp(fixture_path('archives/with_comicinfo.cbz'), path)

  it 'leaves a file it has seen only once' do
    arrive

    expect(watcher.poll).to eq []
  end

  it 'imports a file whose size is the same two polls running, and organizes it' do
    arrive
    watcher.poll
    results = watcher.poll

    imported = results.map { [it.status, it.path] }

    expect(imported).to eq [[:imported, 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz']]
    expect(File.exist?(download)).to be true
  end

  it 'waits while a file is still growing' do
    File.write download, 'PK'
    watcher.poll
    File.write download, 'PK and more'

    expect(watcher.poll).to eq []
  end

  it 'imports each file once' do
    arrive
    2.times { watcher.poll }

    expect(watcher.poll).to eq []
  end

  it 'moves files in when told to' do
    arrive
    mover = described_class.new(library:, folder:, move: true)
    2.times { mover.poll }

    expect(File.exist?(download)).to be false
  end

  it 'looks in folders inside, and skips hidden and partial downloads' do
    FileUtils.mkdir_p File.join(folder, 'Saga (2012)')
    arrive File.join(folder, 'Saga (2012)', 'Saga v01 002 (2012).cbz')
    %w[.hidden.cbz Saga.cbz.part Saga.cbz.!qB Saga.cbz.tmp notes.txt].each { arrive File.join(folder, it) }
    watcher.poll

    expect(watcher.poll.map(&:source)).to eq [File.join(folder, 'Saga (2012)', 'Saga v01 002 (2012).cbz')]
  end

  it 'polls on an interval, reporting each import' do
    arrive
    waits    = []
    reported = []

    watcher.run(interval: 30, polls: 3, wait: ->(seconds) { waits << seconds }) { reported.concat it }

    expect(waits).to eq [30, 30]
    expect(reported.map(&:status)).to eq [:imported]
  end
end

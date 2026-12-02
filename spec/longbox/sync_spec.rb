RSpec.describe Longbox::Sync do
  let(:folder)      { copy_fixture 'libraries/split' }
  let(:library)     { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: temporary_folder }
  let(:destination) { File.join temporary_folder, 'backup' }

  def sync = described_class.new(library:).sync(destination)

  it 'copies the metadata root and each reachable content root' do
    result = sync

    expect(File.exist?(File.join(destination, '_longbox.yml'))).to be true
    expect(File.exist?(File.join(destination, 'Inbox/Paper Girls 001 (2015).cbz'))).to be true
    expect(File.exist?(File.join(destination,
                                 'archive/Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz'))).to be true
    expect(result.copied).to eq 3
    expect(result.unreachable).to eq ['offline']
  end

  it 'makes the copy a library whose content roots are inside it' do
    sync
    copy = Longbox::Library.new path: destination

    expect(copy.id).to eq library.id
    expect(copy.content_roots.map { [it.id, it.path] }).to eq [
      ['main', destination],
      ['archive', File.join(destination, 'archive')],
      ['offline', File.join(destination, 'offline')]
    ]
  end

  it 'copies only what is new or changed, and never deletes' do
    sync
    File.write File.join(destination, 'extra.txt'), 'only here'
    File.write File.join(folder, 'laptop/Inbox/notes.txt'), 'new'
    result = sync

    expect([result.copied, result.updated]).to eq [1, 1]
    expect(File.exist?(File.join(destination, 'extra.txt'))).to be true
  end

  it 'refuses a destination inside the library' do
    expect { described_class.new(library:).sync(File.join(folder, 'drive/backup')) }
      .to raise_error Longbox::Error, /inside the library/
  end

  it 'stamps last_synced before copying, so the copy has it too' do
    sync
    stamped = Longbox::Library.new(path: library.path).config.last_synced

    expect(stamped).to match(/\A\d{4}-\d\d-\d\dT/)
    expect(Longbox::Library.new(path: destination).config.last_synced).to eq stamped
  end

  it 'leaves a file whose modified time differs by less than a millisecond' do
    sync
    copied = File.join destination, 'Inbox/Paper Girls 001 (2015).cbz'
    mtime  = File.mtime copied
    File.utime mtime, Time.at(mtime.to_i, (mtime.nsec / 1_000_000 * 1_000_000) + 500, :nsec), copied

    expect(sync.updated).to eq 1 # _longbox.yml, restamped
  end
end

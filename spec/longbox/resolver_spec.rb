RSpec.describe Longbox::Resolver do
  subject(:resolver) { described_class.new library.index }

  let(:library)     { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:saga)        { library.index.find root: 'main', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }
  let(:paper_girls) { library.index.find root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz' }

  before { Longbox::Scanner.new(library:).scan }

  it 'resolves a reference by a metadata id first' do
    reference = Longbox::Reference.new metron: 'saga-2012-1', path: 'somewhere/else.cbz', root: 'main'

    expect(resolver.issue(reference)).to eq saga
  end

  it 'resolves by fingerprint and size next' do
    reference = Longbox::Reference.new fingerprint: paper_girls.fingerprint, path: 'moved.cbz', root: 'main',
                                       size: paper_girls.size

    expect(resolver.issue(reference)).to eq paper_girls
  end

  it 'needs both fingerprint and size' do
    reference = Longbox::Reference.new fingerprint: paper_girls.fingerprint, size: 1

    expect(resolver.issue(reference)).to be_nil
  end

  it 'resolves by root and path last' do
    reference = Longbox::Reference.new fingerprint: 'changed', path: paper_girls.path, root: 'main', size: 1

    expect(resolver.issue(reference)).to eq paper_girls
  end

  it 'is nil for a missing issue' do
    reference = Longbox::Reference.new metron: 'gone', path: 'gone.cbz', root: 'main'

    expect(resolver.issue(reference)).to be_nil
  end
end

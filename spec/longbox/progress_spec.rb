RSpec.describe Longbox::Progress do
  subject(:progress) { described_class.new library: }

  let(:library) { Longbox::Library.new path: copy_fixture('libraries/sample'), data_home: temporary_folder }
  let(:index)   { library.index }
  let(:saga_one)    { issue 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }
  let(:saga_two)    { issue 'Publishers/Image/Saga v01 (2012)/Saga v01 002 (2012).cbz' }
  let(:saga_ten)    { issue 'Publishers/Image/Saga v01 (2012)/Saga v01 010 (2013).cbz' }
  let(:paper_girls) { issue 'Inbox/Paper Girls 001 (2015).cbz' }

  def issue(path) = index.find(root: 'main', path:)
  def saved(slug) = YAML.safe_load_file library.state_path('progress', "#{slug}.yml")

  before { Longbox::Scanner.new(library:).scan }

  it "reads an issue's progress" do
    entry = progress.entry saga_two

    expect(entry.to_h.slice(:page, :pages, :read, :updated)).to eq(page: 1, pages: 2, read: false,
                                                                   updated: '2026-06-04T00:00:00Z')
  end

  it 'has no progress for an issue never opened' do
    expect(progress.entry(saga_ten)).to be_nil
  end

  it "records the page an issue's at, in its series' file" do
    progress.record paper_girls, page: 1, pages: 2

    entry = saved('paper-girls')['issues'].first
    expect(entry.slice('page', 'pages', 'read')).to eq('page' => 1, 'pages' => 2, 'read' => false)
    expect(entry['ref']['path']).to eq 'Inbox/Paper Girls 001 (2015).cbz'
  end

  it 'marks an issue read on its last page' do
    progress.record saga_two, page: 2, pages: 2

    expect(progress.entry(saga_two).read).to be true
    expect(saved('saga')['issues'].size).to eq 2
  end

  it 'keeps an issue read when it is opened again' do
    progress.record saga_one, page: 1, pages: 2

    expect(progress.entry(saga_one).to_h.slice(:page, :read)).to eq(page: 1, read: true)
  end

  it 'marks an issue read or unread' do
    progress.mark saga_ten, read: true
    progress.mark saga_one, read: false

    expect(progress.entry(saga_ten).read).to be true
    expect(progress.entry(saga_one).read).to be false
  end

  it 'lists the issues in progress: past page 1, not read, most recently read first' do
    progress.record paper_girls, page: 2, pages: 5
    sleep 1.1 # progress times are to the second
    progress.record saga_ten, page: 3, pages: 4

    expect(progress.in_progress.map(&:path)).to eq [saga_ten.path, paper_girls.path]
  end

  it 'lists an issue in progress with no time last' do
    progress.record saga_ten, page: 3, pages: 4
    File.write library.state_path('progress', 'untimed.yml'),
               "issues:\n- ref: {root: main, path: 'Inbox/Paper Girls 001 (2015).cbz'}\n  page: 2\n  pages: 5\n"

    expect(progress.in_progress.map(&:path)).to eq [saga_ten.path, paper_girls.path]
  end

  it 'lists the references of read issues' do
    expect(progress.read_references.map(&:path)).to eq ['Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz']
  end
end

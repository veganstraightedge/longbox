RSpec.describe Longbox::Pending do
  subject(:pending) { described_class.new library: }

  let(:folder)      { copy_fixture 'libraries/split' }
  let(:library)     { Longbox::Library.new path: File.join(folder, 'laptop'), data_home: temporary_folder }
  let(:paper_girls) { library.index.find root: 'main', path: 'Inbox/Paper Girls 001 (2015).cbz' }
  let(:destination) { Longbox::Reference.new root: 'archive', path: 'Publishers/Image/Paper Girls (2015)/Paper Girls 001 (2015).cbz' }

  def unplug = FileUtils.mv(File.join(folder, 'drive'), File.join(folder, 'drive-away'))
  def plug_in = FileUtils.mv(File.join(folder, 'drive-away'), File.join(folder, 'drive'))

  before { Longbox::Scanner.new(library:).scan }

  describe 'queueing' do
    it 'saves a move in _longbox/pending/<uuid>.yml' do
      entry = pending.queue_move paper_girls, destination: destination
      saved = YAML.safe_load_file library.state_path('pending', "#{entry.id}.yml")

      expect(entry.id).to match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)
      expect(saved.slice('kind', 'destination')).to eq('kind' => 'move', 'destination' => destination.to_yaml)
      expect(saved['ref']).to eq paper_girls.reference.to_yaml
      expect(saved['created']).to match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/)
    end

    it 'saves an edit' do
      entry = pending.queue_edit paper_girls, changes: { 'Series' => 'Paper Girls', 'Number' => '1' }
      saved = YAML.safe_load_file library.state_path('pending', "#{entry.id}.yml")

      expect(saved.slice('kind',
                         'changes')).to eq('kind' => 'edit', 'changes' => { 'Series' => 'Paper Girls', 'Number' => '1' })
    end

    it 'lists entries oldest first' do
      first  = pending.queue_edit paper_girls, changes: { 'Title' => 'One' }
      second = pending.queue_move paper_girls, destination: destination
      File.write first.path, File.read(first.path).sub(/created: .*/, "created: '2030-01-01T00:00:00Z'")

      expect(pending.entries.map(&:id)).to eq [second.id, first.id]
    end

    it 'merges another edit of the same issue into its entry' do
      pending.queue_edit paper_girls, changes: { 'Title' => 'One', 'Number' => '1' }
      pending.queue_edit paper_girls, changes: { 'Title' => 'Two' }

      expect(pending.entries.map(&:changes)).to eq [{ 'Title' => 'Two', 'Number' => '1' }]
    end

    it 'applies only the entries given' do
      edit = pending.queue_edit paper_girls, changes: { 'Title' => 'One' }
      pending.queue_move paper_girls, destination: destination

      expect(pending.apply(only: [edit]).map(&:status)).to eq [:applied]
      expect(pending.entries.map(&:kind)).to eq ['move']
    end

    it 'applies an edit and then a move of the same issue' do
      pending.queue_edit paper_girls, changes: { 'Title' => 'One' }
      pending.queue_move paper_girls, destination: destination

      expect(pending.apply.map(&:status)).to eq %i[applied applied]
      expect(ComicBook.new(File.join(folder, 'drive', destination.path)).info.title).to eq 'One'
    end
  end

  describe 'applying a move' do
    it 'moves the file once its destination root is reachable' do
      unplug
      pending.queue_move paper_girls, destination: destination

      expect(pending.apply.map(&:status)).to eq [:waiting]
      expect(pending.entries.size).to eq 1

      plug_in
      results = pending.apply

      expect(results.map(&:status)).to eq [:applied]
      expect(File.exist?(File.join(folder, 'drive', destination.path))).to be true
      expect(File.exist?(File.join(folder, 'laptop/Inbox/Paper Girls 001 (2015).cbz'))).to be false
      expect(pending.entries).to eq []
    end

    it 'moves the issue in the index' do
      pending.queue_move paper_girls, destination: destination
      pending.apply

      expect(library.index.find(root: 'archive', path: destination.path).series).to eq 'Paper Girls'
      expect(library.index.find(root: 'main', path: paper_girls.path)).to be_nil
    end

    it 'points favorites at the moved file' do
      Longbox::Favorites.new(library:).tap { it.add paper_girls.reference }.save
      pending.queue_move paper_girls, destination: destination
      pending.apply

      expect(Longbox::Favorites.new(library:).items.map(&:path)).to eq [destination.path]
    end

    it 'keeps a conflict when the file changed since it was queued' do
      pending.queue_move paper_girls, destination: destination
      File.write File.join(folder, 'laptop', paper_girls.path), 'changed'

      results = pending.apply

      expect(results.map { [it.status, it.conflict] }).to eq [%i[conflict changed]]
      expect(results.first.message).to include('changed since')
      expect(pending.entries.size).to eq 1
    end

    it 'applies a changed file when forced' do
      entry = pending.queue_move paper_girls, destination: destination
      File.binwrite File.join(folder, 'laptop', paper_girls.path),
                    "#{File.binread(File.join(folder, 'laptop', paper_girls.path))}x"

      expect(pending.apply(force: [entry.id]).map(&:status)).to eq [:applied]
    end

    it 'never overwrites a taken destination, even when forced' do
      FileUtils.mkdir_p File.dirname(File.join(folder, 'drive', destination.path))
      File.write File.join(folder, 'drive', destination.path), 'here already'
      entry = pending.queue_move paper_girls, destination: destination

      expect(pending.apply(force: [entry.id]).map(&:conflict)).to eq [:exists]
    end

    it 'keeps a conflict when the destination exists' do
      FileUtils.mkdir_p File.dirname(File.join(folder, 'drive', destination.path))
      File.write File.join(folder, 'drive', destination.path), 'here already'
      pending.queue_move paper_girls, destination: destination

      expect(pending.apply.map { [it.status, it.conflict] }).to eq [%i[conflict exists]]
    end
  end

  describe 'applying an edit' do
    let(:saga) { library.index.find root: 'archive', path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz' }

    it 'writes the changes into the comic once its root is reachable, and rereads it' do
      unplug
      pending.queue_edit saga, changes: { 'Title' => 'The Beginning' }

      expect(pending.apply.map(&:status)).to eq [:waiting]

      plug_in
      results = pending.apply

      expect(results.map(&:status)).to eq [:applied]
      expect(ComicBook.new(File.join(folder, 'drive', saga.path)).info.title).to eq 'The Beginning'
      expect(library.index.find(root: 'archive', path: saga.path).title).to eq 'The Beginning'
    end

    it 'keeps when the issue was added' do
      pending.queue_edit saga, changes: { 'Title' => 'The Beginning' }
      pending.apply

      expect(library.index.find(root: 'archive', path: saga.path).added).to eq saga.added
    end

    it 'then moves the comic where its new details belong' do
      pending.queue_edit saga, changes: { 'Series' => 'Saga Deluxe' }
      pending.apply

      moved = 'Publishers/Image/Saga Deluxe v01 (2012)/Saga Deluxe v01 001 (2012).cbz'
      expect(File.exist?(File.join(folder, 'drive', moved))).to be true
      expect(library.index.find(root: 'archive', path: moved).series).to eq 'Saga Deluxe'
    end

    it 'keeps a conflict when the comic is missing' do
      pending.queue_edit saga, changes: { 'Title' => 'The Beginning' }
      File.delete File.join(folder, 'drive', saga.path)
      Longbox::Scanner.new(library:).scan

      expect(pending.apply.map { [it.status, it.conflict] }).to eq [%i[conflict missing]]
    end
  end
end

RSpec.describe Longbox::Config do
  describe 'defaults' do
    subject(:config) { described_class.new path: fixture_path('configs/minimal/_longbox.yml') }

    it 'reads the version' do
      expect(config.version).to eq 1
    end

    it 'names the library after its folder' do
      expect(config.name).to eq 'minimal'
    end

    it 'keeps the library organized' do
      expect(config.organize?).to be true
    end

    it 'names files series, volume, number and year' do
      expect(config.filename_template).to eq '{series:sort} v{volume:2} {number:3} ({year})'
    end

    it 'has one content root, the metadata root' do
      expect(config.content_roots).to eq [{ id: 'main', path: '.' }]
    end

    it 'puts the inbox and publishers in the first content root' do
      expect([config.inbox_root, config.publishers_root]).to eq %w[main main]
    end

    it 'has no publishers, aliases, tags or exceptions' do
      expect([config.publishers, config.publisher_aliases, config.tags, config.exceptions]).to eq [[], {}, [], []]
    end

    it 'has no id, times or last sync until written' do
      expect([config.id, config.created, config.updated, config.last_synced]).to eq [nil, nil, nil, nil]
    end
  end

  describe "a library from Longbox's scripts" do
    subject(:config) { described_class.new path: fixture_path('configs/scripts/_longbox.yml') }

    it 'reads its rules' do
      expect([config.publishers, config.tags,
              config.exceptions]).to eq [['2000 AD', 'Image'], ['(digital)', '{Three}'], ['{Three}']]
    end

    it 'reads its publisher aliases' do
      expect(config.publisher_aliases).to eq('2000 AD' => ['2000AD'], 'Image' => ['Image Comics'])
    end

    it 'reads its times' do
      expect([config.created, config.updated, config.last_synced])
        .to eq %w[2025-12-25T22:17:27Z 2026-12-02T01:00:35Z 2026-12-02T02:11:53Z]
    end

    it 'migrates its sync destination to an archive content root' do
      expect(config.content_roots).to eq [{ id: 'main', path: '.' }, { id: 'archive', path: '/Volumes/O1/Longbox' }]
    end

    it 'keeps the inbox in the main root and publishers in the archive' do
      expect([config.inbox_root, config.publishers_root]).to eq %w[main archive]
    end

    it 'drops its sync destination' do
      expect(config.sync_destination).to be_nil
    end
  end

  describe '#save' do
    let(:folder) { Dir.mktmpdir }
    let(:path)   { File.join folder, '_longbox.yml' }
    let(:saved)  { YAML.safe_load_file path }

    before { FileUtils.cp fixture_path('configs/scripts/_longbox.yml'), path }
    after  { FileUtils.rm_rf folder }

    it 'keeps keys it does not know' do
      described_class.new(path:).save

      expect(saved['sort_publishers']).to be true
    end

    it 'writes the migrated content roots and drops the sync destination' do
      described_class.new(path:).save

      expect(saved.slice('content_roots', 'inbox_root', 'publishers_root', 'sync_destination')).to eq(
        'content_roots'   => [{ 'id' => 'main', 'path' => '.' }, { 'id' => 'archive', 'path' => '/Volumes/O1/Longbox' }],
        'inbox_root'      => 'main',
        'publishers_root' => 'archive'
      )
    end

    it 'restamps updated and keeps created' do
      described_class.new(path:).save

      expect(saved['created']).to eq '2025-12-25T22:17:27Z'
      expect(saved['updated']).to match(/\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/)
      expect(saved['updated']).not_to eq '2026-12-02T01:00:35Z'
    end

    it 'gives the library a lowercase UUID once' do
      described_class.new(path:).save
      first_id = saved['id']
      described_class.new(path:).save

      expect(first_id).to match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/)
      expect(saved['id']).to eq first_id
    end

    it 'writes a new library with its version and times' do
      new_path = File.join folder, 'new', '_longbox.yml'
      described_class.new(path: new_path).save
      written = YAML.safe_load_file new_path

      expect(written['version']).to eq 1
      expect(written['created']).to eq written['updated']
    end

    it 'writes changed settings' do
      config = described_class.new(path:)
      config.publishers = ['Image', 'Dark Horse']
      config.tags = ['(c2c)']
      config.exceptions = []
      config.publisher_aliases = { 'Image' => ['Image Comics'] }
      config.organize = false
      config.filename_template = '{series} {number:3}'
      config.name = 'Comics'
      config.last_synced = '2026-12-03T00:00:00Z'
      config.save

      expect(saved.slice('publishers', 'tags', 'exceptions', 'publisher_aliases', 'organize', 'filename_template', 'name',
                         'last_synced'))
        .to eq(
          'publishers'        => ['Image', 'Dark Horse'],
          'tags'              => ['(c2c)'],
          'exceptions'        => [],
          'publisher_aliases' => { 'Image' => ['Image Comics'] },
          'organize'          => false,
          'filename_template' => '{series} {number:3}',
          'name'              => 'Comics',
          'last_synced'       => '2026-12-03T00:00:00Z'
        )
    end
  end
end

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
end

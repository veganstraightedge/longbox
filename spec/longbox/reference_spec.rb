RSpec.describe Longbox::Reference do
  let(:yaml) do
    {
      'root'        => 'archive',
      'path'        => 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz',
      'size'        => 123,
      'fingerprint' => 'ab12',
      'metron'      => 'saga-2012-1'
    }
  end

  it 'reads a YAML mapping' do
    reference = described_class.from_yaml yaml

    expect(reference.to_h).to eq(
      comic_vine: nil, fingerprint: 'ab12', gcd: nil, metron: 'saga-2012-1',
      path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz', root: 'archive', size: 123
    )
  end

  it 'writes a YAML mapping in the format order, leaving out empty keys' do
    yaml_keys = described_class.from_yaml(yaml).to_yaml.keys

    expect(yaml_keys).to eq %w[root path size fingerprint metron]
  end

  it 'is made from an issue' do
    root      = Longbox::ContentRoot.new id: 'main', path: fixture_path('libraries/sample')
    issue     = Longbox::IssueFile.new(root:, path: 'Publishers/Image/Saga v01 (2012)/Saga v01 001 (2012).cbz').issue
    reference = issue.reference

    expect(reference.to_h).to eq(comic_vine: '338424', fingerprint: issue.fingerprint, gcd: '1103513', metron: 'saga-2012-1',
                                 path: issue.path, root: 'main', size: issue.size)
  end
end

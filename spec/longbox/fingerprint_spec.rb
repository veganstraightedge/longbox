RSpec.describe Longbox::Fingerprint do
  it 'hashes the first and last 64 KiB of a large file' do
    fingerprint = described_class.new fixture_path('fingerprints/large.bin')

    expect(fingerprint.to_s).to eq 'ac5a3f4bf48b232ba3d57dbf0c66e0bb67e40a3ee276437feef4d78d259507b0'
  end

  it 'hashes the whole of a small file' do
    fingerprint = described_class.new fixture_path('fingerprints/small.bin')

    expect(fingerprint.to_s).to eq 'ea07322e8fd30609323e89be7d2c8b6a20865a54486d8f7d9f2de5a9f8d0f9b3'
  end
end

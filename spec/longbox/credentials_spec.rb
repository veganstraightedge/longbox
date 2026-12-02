RSpec.describe Longbox::Credentials do
  let(:path) do
    copied = File.join temporary_folder, 'credentials.yml'
    FileUtils.cp fixture_path('credentials/credentials.yml'), copied
    File.chmod 0o600, copied

    copied
  end

  it 'reads keys from the environment first' do
    credentials = described_class.new environment: { 'METRON_TOKEN' => 'metron-from-env' }, path: path

    expect(credentials.metron_token).to eq 'metron-from-env'
    expect(credentials.comic_vine_api_key).to eq 'comic-vine-from-file'
  end

  it 'reads keys from the credentials file' do
    credentials = described_class.new environment: {}, path: path

    expect(credentials.metron_token).to eq 'metron-from-file'
  end

  it "reads a source's username and password from the credentials file" do
    credentials = described_class.new environment: {}, path: path

    expect(credentials.source_login("Friend's Longbox")).to eq(password: 'secret', username: 'reader')
    expect(credentials.source_login('Elsewhere')).to be_nil
  end

  it 'has no keys without either' do
    credentials = described_class.new environment: {}, path: File.join(temporary_folder, 'none.yml')

    expect([credentials.metron_token, credentials.comic_vine_api_key]).to eq [nil, nil]
  end

  it 'refuses a credentials file others can read' do
    File.chmod 0o644, path

    expect { described_class.new(environment: {}, path:).metron_token }.to raise_error Longbox::Error, /chmod 600/
  end

  it 'defaults to ~/.config/longbox/credentials.yml' do
    expect(described_class.new(environment: {}).path).to eq File.join(Dir.home, '.config', 'longbox', 'credentials.yml')
  end
end

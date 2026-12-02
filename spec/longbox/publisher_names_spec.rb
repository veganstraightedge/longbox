RSpec.describe Longbox::PublisherNames do
  subject(:names) do
    described_class.new publishers: ['Image', 'Dark Horse'], aliases: { 'DC Comics' => ['DC'], 'Image' => ['Image Comics'] }
  end

  it 'turns an alias into its canonical name, ignoring case' do
    expect(names.canonical('image comics')).to eq 'Image'
    expect(names.canonical('DC')).to eq 'DC Comics'
  end

  it 'writes a known publisher as it is listed' do
    expect(names.canonical('dark horse')).to eq 'Dark Horse'
  end

  it 'keeps any other name' do
    expect(names.canonical('Boom! Studios')).to eq 'Boom! Studios'
  end

  it 'keeps no name as none' do
    expect(names.canonical(nil)).to be_nil
  end
end

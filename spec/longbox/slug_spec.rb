RSpec.describe Longbox::Slug do
  def slug(name, taken: []) = described_class.new(name, taken:).to_s

  it 'lowercases and joins words with hyphens' do
    expect(slug('Summer Reading')).to eq 'summer-reading'
  end

  it 'drops accents' do
    expect(slug('Pokémon Adventures')).to eq 'pokemon-adventures'
  end

  it 'turns each run of other characters into one hyphen and trims them' do
    expect(slug('  Sandman, The: v02 (1989)!  ')).to eq 'sandman-the-v02-1989'
  end

  it 'is untitled when nothing is left' do
    expect(slug('!!!')).to eq 'untitled'
  end

  it 'numbers a slug that is taken' do
    expect(slug('Summer Reading', taken: %w[summer-reading summer-reading-2])).to eq 'summer-reading-3'
  end
end

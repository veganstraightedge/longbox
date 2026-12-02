RSpec.describe Longbox::ComicInfoEdit do
  let(:xml) do
    <<~XML
      <?xml version="1.0" encoding="utf-8"?>
      <ComicInfo>
        <Series>Saga</Series>
        <Number>1</Number>
        <Notes>Kept</Notes>
        <Unknown>Also kept</Unknown>
      </ComicInfo>
    XML
  end

  def edited(changes, from: xml) = ComicInfo.load(described_class.new(changes).apply(from))

  it 'changes elements' do
    expect(edited({ 'Number' => '2' }).number).to eq '2'
  end

  it 'adds elements' do
    expect(edited({ 'Title' => 'Chapter Two' }).title).to eq 'Chapter Two'
  end

  it 'clears elements for an empty value' do
    expect(edited({ 'Notes' => '' }).notes).to eq ''
  end

  it 'keeps the elements it does not change, even unknown ones' do
    applied = described_class.new('Number' => '2').apply(xml)

    expect(applied).to include '<Notes>Kept</Notes>', '<Unknown>Also kept</Unknown>', '<Series>Saga</Series>'
  end

  it 'starts a ComicInfo.xml when there is none' do
    expect(edited({ 'Series' => 'Saga' }, from: nil).series).to eq 'Saga'
  end
end

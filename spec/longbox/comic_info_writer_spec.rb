RSpec.describe Longbox::ComicInfoWriter do
  let(:folder)    { temporary_folder }
  let(:originals) { File.join temporary_folder, 'originals' }
  let(:edit)      { Longbox::ComicInfoEdit.new('Title' => 'Edited', 'Notes' => '') }

  def write name
    path = File.join folder, name
    FileUtils.cp fixture_path("archives/#{name}"), path

    described_class.new(path:, originals:).write(edit)
  end

  it 'writes into a .cbz in place, keeping its pages' do
    path = write 'with_comicinfo.cbz'
    book = ComicBook.new path

    expect(path).to eq File.join(folder, 'with_comicinfo.cbz')
    expect([book.info.title, book.info.series]).to eq %w[Edited Saga]
    expect(book.pages.size).to eq 2
  end

  it 'writes into a .cbt in place' do
    path = write 'with_comicinfo.cbt'

    expect(path).to eq File.join(folder, 'with_comicinfo.cbt')
    expect(ComicBook.new(path).info.title).to eq 'Edited'
    expect(ComicBook.new(path).pages.size).to eq 4
  end

  it 'converts a .cbr to .cbz first, and moves the original aside' do
    path = write 'with_comicinfo.cbr'

    expect(path).to eq File.join(folder, 'with_comicinfo.cbz')
    expect(ComicBook.new(path).info.title).to eq 'Edited'
    expect(ComicBook.new(path).info.series).to eq 'The Amazing Spider-Man'
    expect(File.exist?(File.join(folder, 'with_comicinfo.cbr'))).to be false
    expect(File.exist?(File.join(originals, 'with_comicinfo.cbr'))).to be true
  end

  it 'refuses to convert over a file that is there' do
    FileUtils.touch File.join(folder, 'with_comicinfo.cbz')

    expect { write 'with_comicinfo.cbr' }.to raise_error Longbox::Error, /already exists/
  end
end

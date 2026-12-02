require 'comicbook'
require 'tmpdir'

module Longbox
  # Makes a .cbz with the same files as another comic archive.
  class CbzConverter
    def initialize source
      @source = source
    end

    # Writes the .cbz at `destination`, which mustn't exist, and returns it.
    def convert to:
      raise Error, "#{to} already exists" if File.exist? to

      Dir.mktmpdir 'longbox' do |temporary|
        pages    = File.join temporary, 'pages'
        archived = File.join temporary, 'archived.cbz'

        ComicBook.new(source).extract to: pages
        ComicBook.new(pages).archive to: archived
        FileUtils.mv archived, to
      end

      to
    end

    private

    attr_reader :source
  end
end

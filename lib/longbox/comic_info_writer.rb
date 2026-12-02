require 'comicbook'
require 'fileutils'
require 'tmpdir'

module Longbox
  # Writes ComicInfo.xml changes into a comic file.
  #
  # .cbz, .cb7 and .cbt are written in place. Any other format is converted to .cbz beside it
  # first, and the original moved into the `originals` folder (the Trash, or _longbox/originals/).
  class ComicInfoWriter
    COMICINFO = 'ComicInfo.xml'.freeze
    WRITABLE  = %w[.cb7 .cbt .cbz].freeze

    attr_reader :path

    def initialize path:, originals:
      @path      = path
      @originals = originals
    end

    def converts? = !WRITABLE.include?(File.extname(path).downcase)

    # Applies the edit, and returns the comic's path afterwards.
    def write edit
      raise Error, "#{destination} already exists" if converts? && File.exist?(destination)

      Dir.mktmpdir 'longbox' do |temporary|
        pages = File.join temporary, 'pages'
        ComicBook.new(path).extract to: pages

        info_path = File.join pages, COMICINFO
        existing  = File.exist?(info_path) ? File.read(info_path) : nil
        File.write info_path, edit.apply(existing)

        archived = File.join temporary, "archived#{File.extname(destination)}"
        ComicBook.new(pages).archive to: archived

        move_original_aside if converts?
        FileUtils.mv archived, destination
      end

      destination
    end

    private

    attr_reader :originals

    def destination
      return path unless converts?

      File.join File.dirname(path), "#{File.basename(path, '.*')}.cbz"
    end

    def move_original_aside
      FileUtils.mkdir_p originals

      name  = File.basename path
      taken = File.exist? File.join(originals, name)
      name  = "#{File.basename(path, '.*')} #{Time.now.utc.strftime '%Y%m%d%H%M%S'}#{File.extname(path)}" if taken

      FileUtils.mv path, File.join(originals, name)
    end
  end
end

require 'comicbook'
require 'comicinfo'

module Longbox
  # Reads a comic file's details: from its ComicInfo.xml, then its file name, then its folders.
  class IssueFile
    EXTENSIONS = %w[cba cbr cbt cbz cb7 epub pdf].freeze

    COMICINFO = 'comicinfo'.freeze
    FILENAME  = 'filename'.freeze

    attr_reader :root, :path

    # `root` is a ContentRoot and `path` is relative to it. `cleaner` reads the file name, with
    # the library's rules.
    def initialize root:, path:, cleaner: ComicInfo::FilenameCleaner.new
      @root    = root
      @path    = path
      @cleaner = cleaner
    end

    def self.comic? path
      EXTENSIONS.include? File.extname(path).delete_prefix('.').downcase
    end

    def absolute_path = root.absolute(path)

    def issue
      Issue.new(
        id:              nil,
        root:            root.id,
        path:            path,
        size:            File.size(absolute_path),
        mtime:           File.mtime(absolute_path).to_f,
        added:           nil,
        fingerprint:     Fingerprint.new(absolute_path).to_s,
        format:          File.extname(path).delete_prefix('.').downcase,
        metadata_source: info ? COMICINFO : FILENAME,
        series:          text(info&.series) || filename_details[:series] || series_folder,
        number:          text(info&.number) || filename_details[:number],
        volume:          integer(info&.volume) || filename_details[:volume],
        year:            integer(info&.year) || filename_details[:year],
        month:           integer(info&.month),
        title:           text(info&.title),
        publisher:       text(info&.publisher) || publisher_folder || filename_details[:publisher],
        imprint:         text(info&.imprint),
        writer:          text(info&.writer),
        penciller:       text(info&.penciller),
        inker:           text(info&.inker),
        colorist:        text(info&.colorist),
        letterer:        text(info&.letterer),
        cover_artist:    text(info&.cover_artist),
        editor:          text(info&.editor),
        summary:         text(info&.summary),
        genre:           text(info&.genres_raw_data),
        tags:            tags,
        characters:      text(info&.characters_raw_data),
        teams:           text(info&.teams_raw_data),
        story_arc:       text(info&.story_arcs_raw_data),
        web:             text(info&.web),
        page_count:      page_count,
        manga:           enum(info&.manga),
        age_rating:      enum(info&.age_rating),
        metron:          metadata_ids[:metron],
        comic_vine:      metadata_ids[:comic_vine],
        gcd:             metadata_ids[:gcd]
      )
    end

    # The file's ComicInfo.xml, or nil when it has none or can't be read.
    def info
      return @info if defined? @info

      @info = begin
        ComicBook.new(absolute_path).info
      rescue StandardError
        nil
      end
    end

    private

    attr_reader :cleaner

    def filename_details
      @filename_details ||= FilenameDetails.new(path, cleaner:).to_h
    end

    def metadata_ids
      @metadata_ids ||= info ? MetadataIds.new(info.web_links).to_h : {}
    end

    # Publishers/<Publisher>/<Series folder>/<file>
    def folders
      @folders ||= path.split('/')[0...-1]
    end

    # The file name's @Tags, such as "@Adult", space-separated
    def tags
      found = File.basename(path, '.*').scan(/(?<!\S)@[^\s@]+/)

      found.empty? ? nil : found.join(' ')
    end

    def publisher_folder
      return nil unless folders.first == Library::PUBLISHERS_FOLDER

      folders[1]
    end

    def series_folder
      return nil unless folders.first == Library::PUBLISHERS_FOLDER

      folder = folders[2]
      return nil if folder.nil?

      folder.sub(/ \(\d{4}\)\z/, '').sub(/ v\d+\z/i, '')
    end

    def text value
      stripped = value.to_s.strip

      stripped.empty? ? nil : stripped
    end

    def integer value
      return nil if value.nil? || value == ComicInfo::Enums::DEFAULT_INTEGER

      value
    end

    def enum value
      known = text value

      known == ComicInfo::Enums::DEFAULT_ENUM_UNKNOWN ? nil : known
    end

    def page_count
      return nil if info.nil?

      info.page_count.positive? ? info.page_count : nil
    end
  end
end

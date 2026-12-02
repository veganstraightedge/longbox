require 'comicbook'

module Longbox
  # An issue's cover and page images, for serving.
  #
  # The cover is the one saved beside the index (covers/<fingerprint>.jpg) when there is one, so it
  # works with the drive unplugged; else comicbook's cover thumbnail. Pages are read one at a time,
  # without extracting the archive, and can be scaled down to a maximum width.
  class IssueImages
    COVERS_FOLDER      = 'covers'.freeze
    COVER_LONGEST_SIDE = 600

    CONTENT_TYPES = {
      '.bmp'  => 'image/bmp',
      '.gif'  => 'image/gif',
      '.jpeg' => 'image/jpeg',
      '.jpg'  => 'image/jpeg',
      '.png'  => 'image/png',
      '.webp' => 'image/webp'
    }.freeze

    JPEG = 'image/jpeg'.freeze

    Image = Data.define :data, :content_type

    def initialize library:, issue:
      @library = library
      @issue   = issue
    end

    def cover_path = File.join(library.index_folder, COVERS_FOLDER, "#{issue.fingerprint}.jpg")

    # The cover as a JPEG Image, or nil when there's no saved cover and the file can't be reached
    # or its cover read
    def cover
      return Image.new(data: File.binread(cover_path), content_type: JPEG) if File.exist? cover_path
      return nil unless reachable?

      data = cover_thumbnail
      data && Image.new(data:, content_type: JPEG)
    end

    # comicbook's cover thumbnail, or nil when it can't be read
    def cover_thumbnail
      comic_book.cover_thumbnail longest_side: COVER_LONGEST_SIDE
    rescue StandardError
      nil
    end

    # How many pages, or nil when the file can't be reached
    def page_count
      return nil unless reachable?

      pages.size
    end

    # A page, numbered from 0, scaled down to max_width (as a JPEG) when it's wider
    def page number, max_width: nil
      raise Error, "#{issue.path} can't be reached" unless reachable?

      found = pages[number] if number.between?(0, pages.size - 1)
      raise Error, "No page #{number} in #{issue.path}" if found.nil?

      data = comic_book.page_data found
      return Image.new(data:, content_type: content_type(found.path)) unless max_width

      scaled max_width, data:, path: found.path
    end

    private

    attr_reader :library, :issue

    def root = library.content_root(issue.root)
    def file = root.absolute(issue.path)

    def reachable? = root.reachable? && File.exist?(file)

    def comic_book
      @comic_book ||= ComicBook.new file
    end

    def pages
      @pages ||= comic_book.pages
    end

    def content_type(path) = CONTENT_TYPES.fetch(File.extname(path).downcase, 'application/octet-stream')

    def scaled max_width, data:, path:
      require 'vips'

      image = Vips::Image.new_from_buffer data, ''
      return Image.new(data:, content_type: content_type(path)) if image.width <= max_width

      resized = Vips::Image.thumbnail_buffer data, max_width, height: image.height, size: :down
      Image.new(data: resized.jpegsave_buffer(Q: 85), content_type: JPEG)
    end
  end
end

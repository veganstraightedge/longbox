module Longbox
  # One comic file and its details, as the index keeps them.
  #
  # `root` is the content root's id, and `path` is relative to it.
  Issue = Data.define(
    :id,
    :root, :path,
    :size, :mtime, :added, :fingerprint, :format,
    :metadata_source,
    :series, :number, :volume, :year, :month, :title,
    :publisher, :imprint, :writer, :penciller, :inker, :colorist, :letterer,
    :cover_artist, :editor, :summary, :genre, :tags, :characters, :teams,
    :story_arc, :web, :page_count, :manga, :age_rating,
    :metron, :comic_vine, :gcd
  ) do
    def file_name = File.basename(path)

    # A reference to this issue, for Lists, favorites, progress and pending entries.
    def reference
      Reference.new comic_vine:, fingerprint:, gcd:, metron:, path:, root:, size:
    end
  end
end

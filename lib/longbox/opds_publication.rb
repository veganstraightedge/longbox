require 'erb'
require 'opds/feed'

module Longbox
  # An indexed issue as an OPDS publication.
  #
  # Its file (an acquisition link) and pages (a Page Streaming link, with the page count and the
  # last page read from progress) are only linked while its root is reachable. Its cover is
  # linked while it's reachable or has a saved cover.
  class OPDSPublication
    def initialize library:, issue:, progress:
      @library  = library
      @issue    = issue
      @progress = progress
    end

    def to_publication
      OPDS::Publication.new(
        title:           title,
        identifier:      "urn:longbox:#{issue.fingerprint}",
        authors:         names(issue.writer).map { OPDS::Contributor.new name: it },
        images:          images,
        links:           links,
        number_of_pages: page_count,
        published:       issue.year&.to_s,
        publisher:       issue.publisher,
        series:          issue.series ? [OPDS::Series.new(name: issue.series, position: issue.number)] : [],
        summary:         issue.summary,
        updated:         Time.at(issue.mtime).utc
      )
    end

    # Addressed by fingerprint, which lasts through rebuilding the index, unlike its index id
    def href(path) = "#{OPDSCatalog::ISSUES}/#{issue.fingerprint}#{path}"

    private

    attr_reader :library, :issue, :progress

    def title
      return File.basename(issue.path, '.*') if issue.series.nil?

      numbered = issue.number ? "#{issue.series} ##{issue.number}" : issue.series
      issue.title ? "#{numbered}: #{issue.title}" : numbered
    end

    def names(text) = text.to_s.split(',').map(&:strip).reject(&:empty?)

    def reachable?
      root = library.content_root issue.root

      root.reachable? && File.exist?(root.absolute(issue.path))
    end

    def images
      return [] unless reachable? || File.exist?(issue_images.cover_path)

      [
        OPDS::Link.new(href: href('/cover'), rels: [OPDS::Relation::IMAGE], type: IssueImages::JPEG),
        OPDS::Link.new(href: href('/cover'), rels: [OPDS::Relation::THUMBNAIL], type: IssueImages::JPEG)
      ]
    end

    def links
      return [] unless reachable?

      # Ends in the file name, so a client names its download after it
      file_link = OPDS::Link.new href:  href("/file/#{ERB::Util.url_encode issue.file_name}"),
                                 rels:  [OPDS::Relation::OPEN_ACCESS],
                                 type:  OPDSCatalog::MEDIA_TYPES.fetch(File.extname(issue.path).downcase,
                                                                       'application/octet-stream'),
                                 title: issue.file_name

      [file_link, page_stream_link].compact
    end

    def page_stream_link
      count = page_count
      return nil if count.nil? || count.zero?

      entry       = progress.entry issue
      read_date   = entry&.updated && Time.iso8601(entry.updated)
      page_stream = OPDS::PageStream.new count:, last_read: entry&.page, last_read_date: read_date

      OPDS::Link.new href:        href('/pages/{pageNumber}?width={maxWidth}'),
                     rels:        [OPDS::Relation::PAGE_STREAM],
                     type:        IssueImages::JPEG,
                     templated:   true,
                     page_stream: page_stream
    end

    def page_count
      return @page_count if defined? @page_count

      @page_count = issue.page_count || issue_images.page_count
    end

    def issue_images
      @issue_images ||= IssueImages.new(library:, issue:)
    end
  end
end

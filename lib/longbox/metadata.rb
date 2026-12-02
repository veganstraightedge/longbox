require 'comicinfo'
require 'comicinfo/local'
require 'nokogiri'

module Longbox
  # Looks issues' details up and writes them into their ComicInfo.xml.
  #
  # comicinfo-local is the front door: each online source (Metron, Comic Vine, the GCD) is asked
  # first, with what it answers saved into the local cache, then matches come from the cache.
  # Applying a match fills the issue's blanks from it, through a pending edit, so an issue on an
  # unplugged drive is written once the drive is back.
  class Metadata
    # How many of each online source's matches are fetched in full into the cache
    FETCHED_PER_SOURCE = 5

    attr_reader :warnings

    # `sources` are online comicinfo metadata sources, recording into `local`.
    def initialize library:, local: ComicInfo::Local.new, sources: []
      @library  = library
      @local    = local
      @sources  = sources
      @warnings = []
    end

    # ComicInfo::Match objects for the issue, best first
    def matches issue
      info = comic_info issue
      return [] if local.missing_details(info)

      sources.each { fetch_into_cache it, info }
      local.matches info
    end

    # Fills the issue's blanks from the match, and returns the Pending results.
    def apply issue, match_id:
      found   = found_issue match_id
      current = comic_info issue
      changes = changes_between current, current.with_blanks_filled_from(found)
      return [] if changes.empty?

      pending = Pending.new(library:)
      entry   = pending.queue_edit issue, changes: changes

      pending.apply only: [entry]
    end

    private

    attr_reader :library, :local, :sources

    def found_issue match_id
      local.issue ComicInfo::Match.new(id: match_id, heading: match_id, series: '')
    rescue ComicInfo::Local::InvalidIssueIDError, ComicInfo::Local::NotSavedError => e
      raise Error, "No saved issue #{match_id}: #{e.message}"
    end

    def fetch_into_cache source, info
      return if source.missing_details(info)

      source.matches(info).first(FETCHED_PER_SOURCE).each { source.issue it }
    rescue StandardError => e
      warnings << "#{source.name}: #{e.message}"
    end

    # The issue's ComicInfo.xml when its file is reachable, or else one made from the index
    def comic_info issue
      root = library.content_root issue.root
      info = IssueFile.new(root:, path: issue.path).info if root.reachable? && File.exist?(root.absolute(issue.path))

      info || indexed_info(issue)
    end

    def indexed_info issue
      fields = {
        'Number'    => issue.number,
        'Publisher' => issue.publisher,
        'Series'    => issue.series,
        'Title'     => issue.title,
        'Volume'    => issue.volume,
        'Year'      => issue.year
      }

      document = Nokogiri::XML::Document.new
      root     = document.create_element 'ComicInfo'
      fields.each { |name, value| root.add_child document.create_element(name, value.to_s) unless value.to_s.empty? }
      document.root = root

      ComicInfo::Issue.new document.to_xml
    end

    # Element names and values that differ, leaving out Pages
    def changes_between current, updated
      before = elements current
      after  = elements updated

      after.reject { |name, value| before[name] == value }
    end

    def elements issue
      document = Nokogiri::XML issue.to_xml

      document.root.element_children.reject { it.name == 'Pages' }.to_h { [it.name, it.text] }
    end
  end
end

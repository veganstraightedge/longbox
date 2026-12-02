require 'find'

module Longbox
  # Imports comics that land in a folder, such as Mylar3's or Kapowarr's completed-download
  # folder: a leaf adapter at the edge, so Longbox depends on no *arr app.
  #
  # It polls the folder (and the folders in it). A comic file is imported (see Importer, which
  # organizes it) once its size is the same two polls running, so a half-written download isn't
  # taken. Hidden files and partial downloads (.part, .!qB, .tmp, .crdownload) are skipped, and
  # each file is imported once.
  class WatchFolder
    DEFAULT_INTERVAL = 30
    PARTIAL          = %w[.!qb .crdownload .part .tmp].freeze

    def initialize library:, folder:, move: false
      @library  = library
      @folder   = File.expand_path folder
      @move     = move
      @sizes    = {}
      @imported = []
    end

    # Looks once, and imports what's settled. Returns the Importer results.
    def poll
      current = comic_sizes
      settled = current.select { |path, size| sizes[path] == size && !imported.include?(path) }.keys
      @sizes  = current
      return [] if settled.empty?

      imported.concat settled
      Importer.new(library:).import settled, move: move
    end

    # Polls every interval seconds, yielding each poll's results, until stopped, or `polls` times.
    # `wait` waits between polls (by default, sleep).
    def run interval: DEFAULT_INTERVAL, polls: nil, wait: ->(seconds) { sleep seconds }
      count = 0

      loop do
        results = poll
        yield results if block_given? && results.any?

        count += 1
        break if polls && count >= polls

        wait.call interval
      end
    end

    private

    attr_reader :library, :folder, :move, :sizes, :imported

    # { path => size } for each comic file in the folder now
    def comic_sizes
      found = {}
      return found unless File.directory? folder

      Find.find folder do |path|
        name = File.basename path
        Find.prune if path != folder && name.start_with?('.')
        next unless File.file?(path) && IssueFile.comic?(name)
        next if PARTIAL.include? File.extname(name).downcase

        found[path] = File.size path
      end

      found
    end
  end
end

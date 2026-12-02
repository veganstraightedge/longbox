module Longbox
  # Works out the publisher of an issue that has none, as Longbox's auto_publishers.rb did:
  #
  # 1. The publisher whose folder already holds a series folder of the same name, ignoring case,
  #    learned from the indexed Publishers/<Publisher>/<Series folder>/ paths (so it works with
  #    the drive unplugged).
  # 2. A known publisher or alias named in the file name, as whole words, ignoring case.
  class PublisherLearner
    def initialize library:
      @library = library
    end

    def publisher series_folder:, file_name:
      by_folder[series_folder.downcase] || named_in(file_name)
    end

    private

    attr_reader :library

    def by_folder
      @by_folder ||= library.index.issues.each_with_object({}) do |issue, learned|
        folders = issue.path.split('/')
        next unless folders.size >= 4 && folders.first == Library::PUBLISHERS_FOLDER

        learned[folders[2].downcase] ||= folders[1]
      end
    end

    def named_in file_name
      name = File.basename file_name, '.*'

      names.each do |other_name, canonical|
        return canonical if name.match?(/(?<![[:alnum:]])#{Regexp.escape other_name}(?![[:alnum:]])/i)
      end

      nil
    end

    # [name, canonical name] for each publisher and alias, longest first
    def names
      @names ||= begin
        config   = library.config
        pairs    = config.publishers.map { [it, it] }
        aliased  = config.publisher_aliases.flat_map { |canonical, aliases| Array(aliases).map { [it.to_s, canonical] } }

        (pairs + aliased).sort_by { -it.first.length }
      end
    end
  end
end

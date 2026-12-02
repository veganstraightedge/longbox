module Longbox
  Publisher = Data.define :issue_count, :name

  # A series and volume from one publisher. `year` is the year of its first issue.
  Series = Data.define :issue_count, :name, :publisher, :volume, :year

  # The publishers and series of some issues, in the order the issues came.
  class Catalog
    def initialize issues
      @issues = issues
    end

    def publishers
      issues.group_by(&:publisher).map do |name, grouped|
        Publisher.new issue_count: grouped.size, name:
      end
    end

    def series
      issues.group_by { [it.publisher, it.series, it.volume] }.map do |(publisher, name, volume), grouped|
        Series.new issue_count: grouped.size, name:, publisher:, volume:, year: grouped.filter_map(&:year).min
      end
    end

    private

    attr_reader :issues
  end
end

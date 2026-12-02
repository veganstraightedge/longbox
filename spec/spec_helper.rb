require 'longbox'
require 'fileutils'
require 'tmpdir'

# Paths in spec/fixtures
module FixtureHelpers
  def fixture_path name
    path = File.join __dir__, 'fixtures', name
    return path if File.exist? path

    raise "Fixture not found: #{name}"
  end
end

RSpec.configure do |config|
  config.include FixtureHelpers

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end

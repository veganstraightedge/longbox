require 'longbox'
require 'longbox/cli'
require 'fileutils'
require 'tmpdir'

# Paths in spec/fixtures
module FixtureHelpers
  def fixture_path name
    path = File.join __dir__, 'fixtures', name
    return path if File.exist? path

    raise "Fixture not found: #{name}"
  end

  # A copy of a fixture folder's contents in a temporary folder, removed after the example.
  def copy_fixture name
    folder = Dir.mktmpdir 'longbox'
    FileUtils.cp_r File.join(fixture_path(name), '.'), folder
    temporary_folders << folder

    folder
  end

  # An empty temporary folder, removed after the example.
  def temporary_folder
    folder = Dir.mktmpdir 'longbox'
    temporary_folders << folder

    folder
  end

  def temporary_folders
    @temporary_folders ||= []
  end
end

RSpec.configure do |config|
  config.include FixtureHelpers

  config.after do
    temporary_folders.each { FileUtils.rm_rf it }
  end

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = '.rspec_status'

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end

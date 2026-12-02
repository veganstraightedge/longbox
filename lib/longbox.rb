require_relative 'longbox/version'
require_relative 'longbox/catalog'
require_relative 'longbox/config'
require_relative 'longbox/content_root'
require_relative 'longbox/filename_details'
require_relative 'longbox/fingerprint'
require_relative 'longbox/issue'
require_relative 'longbox/index'
require_relative 'longbox/issue_file'
require_relative 'longbox/library'
require_relative 'longbox/metadata_ids'
require_relative 'longbox/natural_order'
require_relative 'longbox/query'
require_relative 'longbox/reference'
require_relative 'longbox/resolver'
require_relative 'longbox/scanner'
require_relative 'longbox/search'
require_relative 'longbox/slug'

module Longbox
  class Error < StandardError; end
end

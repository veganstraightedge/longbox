require 'nokogiri'

module Longbox
  # Changes to a ComicInfo.xml: element names to new values, where "" removes the element.
  # Everything else in the document, including elements comicinfo doesn't know, is kept.
  class ComicInfoEdit
    EMPTY_DOCUMENT = %(<?xml version="1.0" encoding="utf-8"?>\n<ComicInfo/>\n).freeze

    attr_reader :changes

    def initialize changes
      @changes = changes
    end

    # The edited XML, from the original XML (or nil for none).
    def apply xml
      document = Nokogiri::XML(xml.to_s.strip.empty? ? EMPTY_DOCUMENT : xml, &:noblanks)
      root     = document.root || raise(Error, 'ComicInfo.xml has no root element')

      changes.each do |name, value|
        element = root.at_xpath(name.to_s)

        if value.to_s.empty?
          element&.remove
        elsif element
          element.content = value.to_s
        else
          root.add_child(document.create_element(name.to_s, value.to_s))
        end
      end

      document.to_xml(indent: 2)
    end
  end
end

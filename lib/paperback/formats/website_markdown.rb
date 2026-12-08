require "paperback/formats/pandoc_base"

module Paperback
  module Formats
    class WebsiteMarkdown < PandocBase
      def type
        "website-markdown"
      end

      def extension
        "md.zip"
      end

      private

      def args
        ["--to=#{writer_path}"]
      end

      def writer_path
        File.expand_path "../../templates/website_markdown.lua", __FILE__
      end
    end
  end
end

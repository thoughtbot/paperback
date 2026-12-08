describe Paperback::Formats::WebsiteMarkdown do
  describe "#extension" do
    it "returns the extension" do
      package = double("package")
      website_markdown = Paperback::Formats::WebsiteMarkdown.new(package)

      expect(website_markdown.extension).to eq("md.zip")
    end
  end

  describe "#type" do
    it "returns the type" do
      package = double("package")
      website_markdown = Paperback::Formats::WebsiteMarkdown.new(package)

      expect(website_markdown.type).to eq("website-markdown")
    end
  end
end

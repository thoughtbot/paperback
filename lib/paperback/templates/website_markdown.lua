local CHUNK_OPTIONS = {
  path_template = "%i.md",
  chunk_level = 2,
  base_heading_level = 1,
  number_sections = true
}

local function chunk_title(chunk)
  return pandoc.utils.stringify(chunk.heading)
end

local function is_chapter(chunk)
  return chunk and chunk.level > 0
end

local CALLOUT_LABELS = {
  caution = "Caution",
  info = "Note",
  note = "Note",
  tip = "Tip",
  warning = "Warning"
}

local function callout_label(div)
  for _, class in ipairs(div.classes) do
    if CALLOUT_LABELS[class] then
      return CALLOUT_LABELS[class]
    end
  end
end

local function labeled_blockquote(label, blocks)
  local label_inlines = pandoc.Inlines { pandoc.Strong(label .. ":"), pandoc.Space() }
  local first = blocks[1]

  if first and (first.t == "Para" or first.t == "Plain") then
    first.content = label_inlines .. first.content
  else
    blocks:insert(1, pandoc.Para(label_inlines))
  end

  return pandoc.BlockQuote(blocks)
end

local function figure_images(figure)
  local images = pandoc.Inlines {}

  figure.content:walk {
    Image = function(image)
      images:insert(image)
    end
  }

  return images
end

local function without_divs_or_figures(blocks)
  return blocks:walk {
    Div = function(div)
      local label = callout_label(div)

      if label then
        return labeled_blockquote(label, div.content)
      end

      return div.content
    end,
    Figure = function(figure)
      local images = figure_images(figure)
      local caption = pandoc.utils.stringify(figure.caption.long)
      local alt = pandoc.utils.stringify(images)
      local replacement = pandoc.Blocks { pandoc.Para(images) }

      if caption ~= "" and caption ~= alt then
        replacement:insert(pandoc.Para { pandoc.Emph(pandoc.utils.blocks_to_inlines(figure.caption.long)) })
      end

      return replacement
    end
  }
end

local function with_top_heading_level_one(blocks)
  local top_level

  blocks:walk {
    Header = function(header)
      top_level = math.min(top_level or header.level, header.level)
    end
  }

  local shift = 1 - (top_level or 1)

  return blocks:walk {
    Header = function(header)
      header.level = header.level + shift
      return header
    end
  }
end

local function without_redundant_fragments(blocks)
  return blocks:walk {
    Link = function(link)
      local path, fragment = link.target:match("^([%w%-]+)%.md#(.+)$")

      if path and path == fragment then
        link.target = path .. ".md"
        return link
      end
    end
  }
end

local function chapter_link(label, chunk)
  return pandoc.Inlines {
    pandoc.Str(label .. ":"),
    pandoc.Space(),
    pandoc.Link(chunk_title(chunk), chunk.path)
  }
end

local function chapter_navigation(chunk)
  local links = pandoc.List()

  if is_chapter(chunk.prev) then
    links:insert(chapter_link("Previous", chunk.prev))
  end

  if is_chapter(chunk.next) then
    links:insert(chapter_link("Next", chunk.next))
  end

  if #links == 0 then
    return pandoc.Blocks {}
  end

  local inlines = pandoc.Inlines {}

  for index, link in ipairs(links) do
    if index > 1 then
      inlines:extend { pandoc.Space(), pandoc.Str("·"), pandoc.Space() }
    end

    inlines:extend(link)
  end

  return pandoc.Blocks { pandoc.HorizontalRule(), pandoc.Para(inlines) }
end

local function table_of_contents(chunks)
  local entries = pandoc.List()

  for _, chunk in ipairs(chunks) do
    if is_chapter(chunk) then
      local entry = pandoc.Plain { pandoc.Link(chunk_title(chunk), chunk.path) }

      if chunk.level == 1 or #entries == 0 then
        entries:insert { blocks = pandoc.Blocks { entry }, children = pandoc.List() }
      else
        entries[#entries].children:insert(pandoc.Blocks { entry })
      end
    end
  end

  return pandoc.BulletList(entries:map(function(entry)
    if #entry.children > 0 then
      entry.blocks:insert(pandoc.BulletList(entry.children))
    end

    return entry.blocks
  end))
end

local function render(blocks, meta, opts)
  local writer_options = {
    columns = opts.columns,
    template = pandoc.template.compile(pandoc.template.default("gfm")),
    wrap_text = "wrap-none"
  }

  return pandoc.write(
    pandoc.Pandoc(blocks, meta),
    "gfm+yaml_metadata_block",
    writer_options
  )
end

local function chapter_markdown(chunk, book_title, opts)
  local blocks = without_redundant_fragments(
    with_top_heading_level_one(without_divs_or_figures(chunk.contents))
  )
  blocks:extend(chapter_navigation(chunk))

  local meta = pandoc.Meta {
    title = chunk_title(chunk),
    book = book_title
  }

  return render(blocks, meta, opts)
end

local function index_markdown(chunks, book_title, opts)
  local blocks = pandoc.Blocks {
    pandoc.Header(1, book_title),
    pandoc.Header(2, "Contents"),
    table_of_contents(chunks)
  }

  return render(blocks, pandoc.Meta { title = book_title }, opts)
end

function ByteStringWriter(doc, opts)
  local book_title = pandoc.utils.stringify(doc.meta.title or "")
  local chunked = pandoc.structure.split_into_chunks(doc, CHUNK_OPTIONS)
  local entries = pandoc.List {
    pandoc.zip.Entry("index.md", index_markdown(chunked.chunks, book_title, opts), 0)
  }

  for _, chunk in ipairs(chunked.chunks) do
    if is_chapter(chunk) then
      entries:insert(pandoc.zip.Entry(chunk.path, chapter_markdown(chunk, book_title, opts), 0))
    end
  end

  return pandoc.zip.Archive(entries):bytestring()
end

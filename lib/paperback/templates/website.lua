local CHAPTER_START = "<% content_for :chapter do %>"

local function heading_levels_raised(html, levels)
  return html
    :gsub("<h(%d)([%s>])", function(level, after)
      return "<h" .. (tonumber(level) - levels) .. after
    end)
    :gsub("</h(%d)>", function(level)
      return "</h" .. (tonumber(level) - levels) .. ">"
    end)
end

local function with_chapter_title_as_h1(page)
  local chapter_start = page:find(CHAPTER_START, 1, true)
  if not chapter_start then
    return page
  end

  local head = page:sub(1, chapter_start - 1)
  local chapter = page:sub(chapter_start)
  local title_level = tonumber(chapter:match("<h(%d)[%s>]"))

  if not title_level or title_level == 1 then
    return page
  end

  return head .. heading_levels_raised(chapter, title_level - 1)
end

function ByteStringWriter(doc, opts)
  local archive = pandoc.zip.Archive(pandoc.write(doc, "chunkedhtml", opts))
  local entries = pandoc.List {}

  for _, entry in ipairs(archive.entries) do
    if entry.path:match("%.html$") then
      local page = with_chapter_title_as_h1(entry:contents())
      entries:insert(pandoc.zip.Entry(entry.path, page, entry.modtime))
    else
      entries:insert(entry)
    end
  end

  return pandoc.zip.Archive(entries):bytestring()
end

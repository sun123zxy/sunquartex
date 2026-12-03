local flag = false
function Pandoc (doc)
  doc.blocks = doc.blocks:walk {
    Header = function (h)
      if h.level == 1 and not flag then -- promote the first H1, even there are already a metadata title
        doc.meta.title = h.content
        quarto.log.output("Promoted H1 to title: " .. pandoc.utils.stringify(h.content))
        flag = true
        if h.identifier ~= '' then
          return pandoc.Div({}, pandoc.Attr(h.identifier))
        end
        return {}
      end
    end
  }
  return doc
end

# Liquid filter that links the organisations named in a project phase's
# free-text `partner` / `foerdergeber` to their websites:
#
#   {{ proj.partner | link_organisations: site.data.partners }}
#   {{ proj.foerdergeber | link_organisations: site.data.funders }}
#
# An entry of the data file is recognised by its name (`name`, `name_de`,
# `name_en`) or any of its `aliases`, as whole words and ignoring case. The
# longest match wins ("Johannes Kepler Universität Linz" before "Linz"), and
# every organisation is linked once per text. Entries without `url` or with
# `hide: true`, and everything not recognised, stay plain text.

require "cgi"

module AistOrganisationLinks
  # Same icon as the other links that leave the site; the non-breaking space
  # keeps it on the line of the last word.
  EXTERNAL_ICON = '&nbsp;<i class="fas fa-arrow-up-right-from-square" aria-hidden="true"></i>'

  NAME_KEYS = %w[name name_de name_en].freeze

  # [[term, url], ...], longest term first
  def self.terms(organisations)
    organisations.flat_map do |org|
      next [] if org["url"].to_s.empty? || org["hide"]

      names = NAME_KEYS.map { |key| org[key] } + Array(org["aliases"])
      names.compact.uniq.map { |name| [name, org["url"]] }
    end.sort_by { |name, _url| -name.length }
  end

  # Non-overlapping [start, end, url], in text order
  def self.matches(text, organisations)
    found = []
    terms(organisations).each do |name, url|
      next if found.any? { |_from, _to, linked| linked == url }

      pattern = /(?<![[:alnum:]])#{Regexp.escape(name)}(?![[:alnum:]])/i
      text.to_enum(:scan, pattern).each do
        from, to = Regexp.last_match.offset(0)
        next if found.any? { |other_from, other_to, _url| from < other_to && other_from < to }

        found << [from, to, url]
        break
      end
    end
    found.sort
  end

  module Filter
    def link_organisations(input, organisations)
      text = input.to_s
      html = +""
      position = 0
      AistOrganisationLinks.matches(text, organisations || []).each do |from, to, url|
        html << CGI.escapeHTML(text[position...from])
        html << %(<a href="#{CGI.escapeHTML(url)}" target="_blank" rel="noopener">#{CGI.escapeHTML(text[from...to])}#{EXTERNAL_ICON}</a>)
        position = to
      end
      html << CGI.escapeHTML(text[position..])
    end
  end
end

Liquid::Template.register_filter(AistOrganisationLinks::Filter)

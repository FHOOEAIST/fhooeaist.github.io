# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Jekyll source for the AIST (Advanced Information Systems and Technology) research group website (University of Applied Sciences Upper Austria, Campus Hagenberg), deployed to GitHub Pages.

**⚠️ Pushing to `main` triggers a live deployment via GitHub Actions.** Test non-trivial changes locally first, or open a pull request: every PR from a branch of this repo gets a preview at `https://aist.fh-hagenberg.at/pr-preview/pr-<N>/` (`.github/workflows/preview.yml`), linked in a PR comment and removed when the PR is closed.

## Commands

**⚠️ The Ruby/Jekyll toolchain lives in WSL, not on Windows.** There is no `ruby`, `bundle`, or `jekyll` on the Windows side — every command below has to be run through WSL, where the repo is mounted at `/mnt/c/public/git/_github/aist.github.io`:

```powershell
wsl -- bash -lc "cd /mnt/c/public/git/_github/aist.github.io && bundle exec jekyll serve"
```

For anything with awkward quoting, write a script into the scratchpad and run `wsl -- bash /mnt/c/.../script.sh` instead of fighting two layers of shell escaping.

```bash
git lfs install          # once, before cloning — all images are tracked via Git LFS
gem install bundler
bundle install
bundle exec jekyll serve # local dev server: http://127.0.0.1:4000/aist.github.io/
```

There is no test suite or linter configured. The closest thing to validation is a successful `jekyll build` plus manual review in the browser.

Pagefind search is not built by `jekyll serve`, so the search UI is empty in local dev. To test it locally, build first, then index:

```bash
bundle exec jekyll build
npx pagefind --site _site
```

Production builds (`.github/workflows/deploy.yml`) run with `JEKYLL_ENV=production`, then run `pagefind` against `_site` and push the result to the `gh-pages` branch, which GitHub Pages serves ("Deploy from a branch"). The push leaves `gh-pages/pr-preview/` alone. The workflow also runs nightly (`0 3 * * *`) and via `workflow_dispatch`, in addition to on every push to `main`.

PR previews (`.github/workflows/preview.yml`) build the same way with `--baseurl /pr-preview/pr-<N>` and `--config _config.yml,_config.preview.yml`; the overlay sets `preview: true`, which switches the robots meta in `_layouts/default.html` to `noindex, nofollow`. Since previews are served under a sub-path, links and image paths must go through `relative_url` (or be bare `src="/..."`, which `img_baseurl.rb` fixes up). PRs from forks get no preview, since their token can't push to `gh-pages`.

## Architecture

### Bilingual content model (jekyll-polyglot)

German is the default language (`default_lang: de`), English is secondary. This affects nearly every content decision in the repo:

- **Collections** (`_posts`, `_projects`, `_publications`, `_theses`) are split into parallel `de/` and `en/` subdirectories; every document has a `lang:` field.
- **Top-level pages** exist twice: `page.html` (German) and `page-en.html` (English) — e.g. `projects.html` / `projects-en.html`.
- Translated pairs are linked by a shared `page_id` front-matter value (e.g. `news:my-post`, `projects:bambi`, `pub:...`, `thesis:...`). `_includes/language-switcher.html` uses this to jump between DE/EN versions of the same content.
- Small hook plugins in `_plugins/`:
  - `lang_to_locale.rb` copies front matter `lang` → `locale` after posts are read (paginate-v2 filters by `locale`, polyglot writes `lang`).
  - `img_baseurl.rb` rewrites bare `src="/..."` attributes in rendered HTML output to include `site.baseurl`, since not all image references go through Liquid's `relative_url` filter.
  - `early_publications.rb` drops publications dated in the future from the collection unless they carry `early: true` (accepted, not yet published papers that should be listed under their real date straight away). Theses are not affected.
  - `project_sort_title.rb` derives `sort_title` on every project (title minus a leading `Projekt`/`Project`, with or without a colon) so the listings can sort projects by the name that distinguishes them rather than clumping a third of them under P.
  - `organisation_links.rb` provides the `link_organisations` filter: `_layouts/project.html` uses it to link the partners and funders named in the phases' free text to their `url` in `_data/partners.yml` / `_data/funders.yml` (matched by name or `aliases`).
  - `project_team.rb` resolves the projects' `team:` lists (see *Project team* below).

### Content collections

Defined in `_config.yml` with default layouts. Front-matter shapes for each are documented with full examples in `README.md` (Internationalization / News / Projects / Publications / Theses sections) — read that before adding content rather than reverse-engineering from existing files. Key points:

- **Projects** (`_projects/{de,en}/slug.md`, layout `_layouts/project.html`) can describe *multiple project phases* in one file: the Markdown body is split on `---` (rendered as `<hr />`) and zipped with the `projects:` front-matter list, so section *N* of the body pairs with `projects[N]`'s metadata (dates, partner, funder). `category` (`ehealth` | `ml` | `cv`) drives the home-page carousels and the projects-listing filter; active vs. completed on the listing page is decided by whether `laufzeitEnd` is in the past.
- **Project team:** an optional `team:` list in the project front matter (the same list in the DE and EN file) names people by the `id` of their `_data/team.yml` member or alumni entry; the first is the contact person (unless they are former staff), the rest are team members in list order, with no roles. `_plugins/project_team.rb` resolves it into `team_contact` / `team_members` (warns about unknown ids and DE/EN differences), and `_includes/project-team.html` renders the box beside the text (`.project-body` grid in `projects.css`; the page drops `container-narrow` only when a team is set). Cards link to `#member-<id>` / `#alumni-<id>` on the team page; `initCollapse()` in `main.js` unfolds the folded alumni grid when the hash points into it.
- **Publications/Theses** use `output: false` (no standalone rendered page per entry) — they're listed/grouped by year on `publications.html` / `theses.html`, with an anchor `permalink` used for search/deep-linking.
- **Publication categories** are a *list* (`categories: [ml, geo]`), not the single `category` that projects use — most papers span several research areas. The taxonomy (ids plus DE/EN labels) lives only in `_data/publication_categories.yml`; both language pages are thin wrappers around `_includes/listing-filter.html` (category + year listboxes plus, for the publications only, a search field over title, reference and DOI that unfolds every year while it is in use and is kept in the hash as `q=`; the theses pages reuse it with `kind="theses"` for category + year + thesis-type filters; theses carry the same `categories:` list, and `thesis_type` is bachelor / master / dissertation) and `_includes/publication-list.html`, so a new category means editing the data file and the affected publications, nothing else. Both listings group entries into `.year-section`s; `initYearSections()` in `main.js` shows only two entries of every year, with a right-aligned "show N more" button (`_includes/year-more.html`) under them; the filter re-applies that rule.
- **Research areas** have one page each (`forschung-{ehealth,ml,cv}.md` + `-en`, `page_id: area:<id>`, `layout: area`). `_layouts/area.html` collects projects (`category contains area`, so list-valued categories count), publications and theses (`categories contains area`) itself; the pages only hold the text, optional `focus` topics (none set yet; for a list curated by the area lead) and an optional `contact` e-mail looked up in `_data/team.yml` (the sidebar shows a contact box only when it is set). They are linked from the *Projects* nav dropdown and from the area headings/links on the home page.
- **Open positions / thesis topics** (`mitarbeit.html` / `mitarbeit-en.html`, `page_id: positions`) are data-driven from `_data/positions.yml` and `_data/thesis_topics.yml`, rendered by `_includes/open-positions.html` and `_includes/thesis-topics.html`; both show an invitation instead of an empty list. Topics reuse `_includes/listing-filter.html` with `kind="topics"` (category + type, no year); `initListingFilter()` picks up every `.listing-item[data-categories]` and treats `data-type` as a space-separated list, since a topic can suit both bachelor and master students.
- **Software & Data** (`software.html` / `software-en.html`, `page_id: software`) is generated from `_data/software.yml` by `_includes/software-list.html`; entries reference their project and the publication to cite by `page_id`. The cards fold like the publication entries (`.listing-item.collapsible`, `initCollapsibles()` in `main.js`): folded they show type, name, area badges and the repository and documentation buttons. The page sits under *Projects* in `_data/nav.yml`, next to the GitHub shortcut.
- **Project output:** publications and theses may carry `projects: [projects:<id>]` (project `page_id`s). `_layouts/project.html` lists the matching entries after the last phase via `_includes/publication-list.html` / `_includes/thesis-list.html` (both take an optional `items` subset; outside the filtered listings their category badges become links into the filtered page), and `_includes/project-links.html` prints the "Project: …" line on each entry. The theses pages render through `_includes/thesis-list.html` too.
- **Partners & funders** are sections at the bottom of the home page (`_includes/home/partners-funders.html`, included by all four `home/*-{de,en}.html`, styles in `assets/css/home-partners.css`, loaded on the home page only): `_includes/funders.html` matches every project phase's free-text `foerdergeber` against the `aliases` in `_data/funders.yml` (plus an optional boolean project `flag`) and lists equally sized funder cards (logo left of the name, two rows of three) by project count (the project list opens as an overlay, closed by `initFunderOverlays()` in `main.js`); `_data/partners.yml` feeds an endless CSS logo carousel linking to the partners' websites (only partners with a `logo`; `scripts/fetch_partner_logos.py` crawls the logos).
- **Team** is not a collection; it's flat data in `_data/team.yml`, rendered directly from `team.html`. Every member and alumni entry has a stable `id` (slug of the name, kept on renames) that project `team:` lists refer to. Each member has a `category` (`professor` | `project_manager` | `researcher` | `student`) whose DE/EN labels live in `_data/team_categories.yml` (German labels are gendered via each member's `gender: m|f`, with a neutral fallback); `role` is free text shown next to it (study programme of student employees). Both language pages render each member through `_includes/team-card.html`, which also shows the optional `interests_de/_en` tags; a full-width bottom row holds the Pure "Details" link (left) and the `orcid` / `scholar` / `github` / `linkedin` icons (right). `alumni:` in the same file lists former staff under the heading "Ehemalige Mitarbeiter*innen" / "Former staff" (`_includes/team-alumni.html`): compact cards with a 3:4 portrait from `assets/images/team/alumni/` (placeholder without `image`), rendered in list order (by last name) and folded to two rows like the completed projects; the section is hidden while the list is empty.
- **Nav** (`_data/nav.yml`) drives the header dropdown menu in `_layouts/default.html`.

### Design variants (`site_design`)

`site_design` in `_config.yml` switches between two complete looks so they can be compared by flipping one value (no content changes involved):

- `waves` – the dark navy header/footer and the wave hero (`_includes/home/waves-{de,en}.html`, `assets/css/home.css`; `animated_header` picks the hero background).
- `tiles` – the light layout in the design language of fh-ooe.at: white header with the logo mark inlined as SVG (`_includes/aist-logo-mark.html`, coloured via `currentColor`), square corners site-wide, flat colour blocks, and a hero built from a mosaic of square tiles (`_includes/home/tiles-{de,en}.html`, `assets/css/home-tiles.css`). `_layouts/default.html` adds `class="design-tiles"` on `<html>` and loads `assets/css/theme-tiles.css` after `main.css` on every page; everything in that sheet is scoped to `html.design-tiles`, so the `waves` variant renders exactly as before when the switch is off (the only markup difference is the `js` class now being added to `<html>` instead of assigned).

`index.html` / `index-en.html` are thin wrappers: front matter, the include picked by `site_design`, and the project-logo carousel script both variants share. The mosaic's two photo tiles are static pictures from `_data/home_mosaic.yml` (path plus DE/EN alt text; the first fills the square tile at the top right, the second the wide 3 : 2 tile along the bottom); they are not linked and do not change. The palette of this variant is deliberately blue only: the AIST blue `--color-primary` (#1e4e79, header/footer colour of the original site) plus its tints; the per-area colours are not used here.

### Layout & styling (2026 redesign)

- `_layouts/default.html` renders the sticky header (`.site-header`, hamburger below 960px), then `<main data-pagefind-body>{{ content }}</main>` with **no inner wrapper** — every page adds its own `<div class="container">` (or `container-narrow`) so hero bands and tinted sections can run full-bleed.
- `_includes/page-header.html` (`title`, `eyebrow`, `lead`, `meta`) is the title band used by all listing pages; `_layouts/prose.html` wraps a Markdown page (history) in that band plus a reading-width `article-body`, with `heading:` / `eyebrow:` front matter overriding the band text.
- `_includes/news-card.html` (expects `post`) is shared by the news listing and the home-page teaser. `_includes/project-card.html` (expects `project`, `is_active`) emits a full card for running projects and a compact logo tile for completed ones; both carry `data-category` for the client-side area filter on the projects pages. The completed-projects grid is folded to its first two rows by `initProjectCollapse()` in `main.js` (the third row fades out, a centred chevron button unfolds it); rows are measured, so the fold follows the viewport and the area filter. The same fold (`[data-project-collapse]` + `[data-project-collapse-bar]` right after it, styles in `main.css`) is reused on the area pages and for the former staff on the team page.
- Category labels for projects are looked up in `_data/publication_categories.yml` (ids `ehealth`/`ml`/`cv` match); a project whose `category` is not in that file (`unknown` on the handful of pure software-engineering projects) is hidden while an area filter is active.
- Design tokens (colors, fonts, radii, shadows) live at the top of `assets/css/main.css`; page-specific sheets (`home`, `projects`, `team`, `contact`, `history`, `impressum`) only add their own components. Site JS (header, collapsible listings, galleries/lightbox, project filter) is in `assets/js/main.js`; the home-page carousel script stays inline in `index*.html`.
- Both logos are white-on-transparent SVGs (`assets/images/aist-logo.svg` mark for the header, `aist-logo-full.svg` with the wordmark for the footer and as news-card placeholder), so header and footer stay dark navy. `assets/images/footer/aist-logo.png` remains only as the Open Graph image.

### Search

Pagefind is integrated as web components (`pagefind-modal`, `pagefind-config`) loaded in `_layouts/default.html`, indexing everything under `<main data-pagefind-body>`. The index is a post-build artifact (see Commands above) — it does not exist until `pagefind` has been run against `_site`, and isn't regenerated by `jekyll serve`.

### Images / Git LFS

All binary image formats are tracked via Git LFS (see `.gitattributes`). Assets live under `assets/images/`, organized by usage area (`team/`, `projects/`, `news/`, ...), and are referenced by absolute path (e.g. `/assets/images/projects/Bambi_logo.png`).

### Content provenance

Some content (news posts, team entries) is periodically added by an external scraper tool run outside this repo (see commits like "rerun scraper" / "scrape new news articles"). The scraper itself is not part of this codebase — only its output commits are.

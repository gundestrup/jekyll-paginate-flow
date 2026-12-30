# Roadmap

## Implemented

* ✅ 2026-12-30 — Auto-created group indexes at each level of a multi-level
  grouping, shipped as opt-in `pagination.group_indexes` (`true` or
  `{per_page:, levels:}`), where the template and every intermediate
  group level paginate over the page-one pages of the groups beneath
  them. Group index pages carry `page.pagination.group_index: true`.
* ✅ 2026-12-30 — `empty: false` consumes (deletes) pagination templates
  that resolve to zero items instead of emitting an empty index.
* ✅ 2026-12-30 — `num` formatting via `pagination.num_format` — preset
  names (`en`, `us`, `eu`, `de`, `da`, `fr`, `space`) or a
  `{thousands_separator, decimal_separator, precision}` hash applied to
  `{{ num }}`/`{{ max }}` in titles.
* ✅ 2026-12-30 — page-1 URLs like `page/1` via
  `pagination.page_templates.page1.permalink` (and automatic numbered
  page-one routes for later config sets of multi-pagination templates).
* ✅ 2026-12-30 — sort styles `asc:cyclic` (rotate by half),
  `asc:frequency` (most frequent value first), and `asc:zigzag`
  (min, max, next-min, next-max), usable with `asc`/`desc`.
* ✅ 2026-12-30 — multiple paginations per template: `pagination` accepts
  a list of independent config hashes.
* ✅ 2026-12-30 — group-index coverage deep-dive: v2 compatibility aliases
  (`cat`/`coll`/`tag`) in group-index paths, collection/generate
  templates with group indexes, `paginator.groups` navigation on index
  pages, and deeper-placeholder title binding on intermediate indexes
  (this uncovered and fixed a bug where internal nodes rejected
  deeper-level placeholders).

## Ideas for features

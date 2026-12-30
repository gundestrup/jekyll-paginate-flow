# frozen_string_literal: true

module Jekyll
module Plugins
module PaginateFlow
module Templates

# Group-index helpers for `VariantExpander`.
# Structure: grouped leaf entries are expanded into a tree whose internal
# nodes become index variants, each with its own route and page size.
class VariantExpander

	private

	# Applies group-index specific config to one internal-node variant: page
	# size override and the public `pagination.group_index` marker.
	def apply_group_index_config!(variant_config, entry)
		return unless entry['group_index']

		page_size = group_index_page_size(variant_config['group_indexes'], entry)
		variant_config['per_page'] = page_size unless page_size.nil?
		variant_config['group_index'] = true
	end

	# Resolves the configured per-page override for one group-index node.
	# `levels` may be keyed by group key name, 1-based depth, or 'root'.
	def group_index_page_size(group_indexes_config, entry)
		group_indexes = Utils.safe_hash(group_indexes_config)
		levels = Utils.safe_hash(group_indexes['levels'])
		key = entry['depth'].to_i.zero? ? 'root' : Utils.safe_hash(entry['levels'].last)['key'].to_s
		value = levels[key] || levels[entry['depth'].to_s] || group_indexes['per_page']
		return nil if value.nil?

		value.to_i.positive? ? value.to_i : nil
	end

	# Group placeholders available on one variant; internal nodes only see
	# their prefix keys.
	def variant_group_keys(entry, group_keys)
		return group_keys unless entry['group_index']

		grouped_permalink_keys(entry)
	end

	# Resolves the template permalink of one internal group-index node from the
	# grouped permalink part, or from the template's own permalink when the node
	# (the root) has no group keys of its own.
	def group_index_template_permalink(template, grouped_permalink, group_values, entry, group_keys, compatibility_mode)
		pattern = grouped_permalink.nil? ? Utils.safe_hash(template.data)['permalink'] : grouped_permalink['template_permalink']
		return nil unless pattern.is_a?(String)

		group_index_route(pattern, group_values, group_keys, compatibility_mode, required_keys: grouped_permalink_keys(entry))
	end

	# Renders a route for one internal group-index node, cutting it at the first
	# path segment that needs a deeper-level group value.
	#
	# `required_keys` that were lost with the cut segment (for example
	# `{{ category }}-{{ sub }}`) are appended as segments of their own, so
	# sibling group indexes always keep distinct routes.
	def group_index_route(pattern, group_values, group_keys, compatibility_mode, required_keys: [])
		allowed = (group_values.keys + group_placeholder_names(group_keys, compatibility_mode)).uniq
		segments = Utils.placeholder_template(
			pattern,
			allowed: allowed,
			context: 'group index permalink',
			allowed_filters: permalink_placeholder_filters(allowed)
		).split('/')
		kept = segments.take_while { |segment| (segment.placeholder_names - group_values.keys).empty? }
		route = kept.map { |segment| segment.render(group_values, default_representation: :slugify) }.join('/')
		return route if kept.length == segments.length

		kept_names = kept.flat_map(&:placeholder_names)
		required_keys.each do |key|
			next if group_key_represented?(key, kept_names, compatibility_mode)

			own_segment = resolve_group_placeholders(
				"{{ #{key} }}",
				group_values,
				default_representation: :slugify,
				context: 'group index permalink'
			)
			route = join_permalink_segments(route, own_segment)
		end
		route = Utils.ensure_leading_slash(route)
		pattern.end_with?('/') ? Utils.ensure_trailing_slash(route) : route
	end

	# Returns true when a group key, or a v2 alias of it, is among the names.
	def group_key_represented?(key, placeholder_names, compatibility_mode)
		return true if placeholder_names.include?(key)
		return false unless compatibility_mode == 'v2'

		placeholder_names.any? { |name| LEGACY_PLACEHOLDER_ALIASES.fetch(name, []).include?(key) }
	end

	# Returns every placeholder name that may refer to the configured group
	# keys, including v2 aliases.
	def group_placeholder_names(group_keys, compatibility_mode)
		names = group_keys.dup
		if compatibility_mode == 'v2'
			LEGACY_PLACEHOLDER_ALIASES.each { |name, keys| names << name if (group_keys & keys).any? }
		end
		names.uniq
	end

	# Expands grouped leaf entries into the emission-ordered entry list. When
	# group indexes are enabled, internal tree nodes (including the root)
	# become entries whose paginated items are their children's page-one
	# objects; entries are ordered deepest-first so children emit before
	# parents.
	def expand_group_index_entries(grouped_entries, max_depth, config)
		grouped_entries.each { |entry| annotate_leaf_entry(entry, max_depth) }
		unless group_indexes_enabled?(config) && max_depth.positive?
			grouped_entries.first['owns_source_template'] = true unless grouped_entries.empty?
			return grouped_entries
		end

		internal_nodes = internal_group_nodes(grouped_entries, max_depth)
		entries = (internal_nodes + grouped_entries).sort_by.with_index { |entry, index| [-entry['depth'], index] }
		root = entries.find { |entry| entry['depth'].zero? }
		root['owns_source_template'] = true
		root['retain_source'] = true
		entries
	end

	# Marks one leaf entry with its tree metadata for emission bookkeeping.
	def annotate_leaf_entry(entry, max_depth)
		entry['depth'] = max_depth
		entry['signature'] = group_entry_signature(Utils.arrayify(entry['levels']), entry)
		entry['group_index'] = false
		entry['children'] = []
	end

	# Builds the deduplicated internal tree nodes (one per unique level
	# prefix, including the depth-0 root) and wires their child references.
	def internal_group_nodes(grouped_entries, max_depth)
		nodes = {}
		grouped_entries.each do |entry|
			levels = Utils.arrayify(entry['levels'])
			(0...max_depth).each do |depth|
				prefix_levels = levels[0...depth]
				signature = group_entry_signature(prefix_levels, entry)
				node = nodes[signature] ||= internal_group_entry(entry, prefix_levels, depth, signature)
				child_signature = group_entry_signature(levels[0..depth], entry)
				next if node['children'].any? { |child| child['signature'] == child_signature }

				node['child_key'] = levels[depth]['key'].to_s
				node['children'] << {
					'signature' => child_signature,
					'order' => levels[depth]['order'].to_i,
					'other' => levels[depth]['other']
				}
			end
		end
		nodes.values
	end

	# Builds the internal-node entry for one level prefix: values, filters
	# and token maps restricted to the prefix keys.
	def internal_group_entry(entry, prefix_levels, depth, signature)
		prefix_keys = prefix_levels.map { |level| level['key'].to_s }
		{
			'filters' => Utils.safe_hash(entry['filters']).slice(*prefix_keys),
			'values' => Utils.safe_hash(entry['values']).slice(*prefix_keys),
			'token_values' => Utils.safe_hash(entry['token_values']).slice(*prefix_keys),
			'levels' => Utils.deep_copy(prefix_levels),
			'group_index' => true,
			'depth' => depth,
			'signature' => signature,
			'children' => []
		}
	end

	# Stable node identity for one entry (or prefix), keyed by level values.
	def group_entry_signature(levels, entry)
		levels.map { |level| "#{level['key']}=#{entry.dig('values', level['key'])}" }.join('|')
	end

	# Returns true when group indexes are enabled on the variant config.
	def group_indexes_enabled?(config)
		Utils.safe_hash(config['group_indexes'])['enabled'] == true
	end
end

end
end
end
end

# frozen_string_literal: true

module Jekyll
module Plugins
module PaginateFlow

# Placeholder formatting helpers shared by pagination and template expansion.
module Utils

	# Resolves page-number placeholders through the shared placeholder pipeline.
	def self.format_page_number(pattern, current_page, max_pages = nil, slugifier: nil)
		values = {
			'num' => placeholder_value(current_page.to_i)
		}
		values['max'] = placeholder_value(max_pages.to_i) unless max_pages.nil?

		parsed_pattern = if pattern.is_a?(Support::PlaceholderTemplate)
							pattern
						else
							placeholder_template(
								pattern,
								allowed: %w[num max],
								context: 'pagination permalink'
							)
						end
		parsed_pattern.render(values, default_representation: :raw, slugifier: slugifier, unresolved: :error)
	end

	# Resolves title and page-number placeholders in one non-recursive pass.
	def self.format_page_title(pattern, title, current_page = nil, max_pages = nil, slugifier: nil, num_format: nil)
		values = {
			'title' => placeholder_value(title),
			'num' => placeholder_value(format_number_placeholder(current_page.to_i, num_format))
		}
		values['max'] = placeholder_value(format_number_placeholder(max_pages.to_i, num_format)) unless max_pages.nil?

		parsed_pattern = if pattern.is_a?(Support::PlaceholderTemplate)
							pattern
						else
							placeholder_template(
								pattern,
								allowed: %w[title num max],
								context: 'pagination title'
							)
						end
		# Bound variant templates may intentionally defer placeholders that a
		# later pipeline stage resolves (e.g. deeper group keys on intermediate
		# group-index pages), so unresolved nodes are preserved literally.
		parsed_pattern.render(values, default_representation: :raw, slugifier: slugifier, unresolved: :preserve)
	end

	# Formats one integer for display using a normalised `num_format` spec
	# (`{thousands_separator, decimal_separator, precision}`). Returns the
	# plain string when no format is configured.
	def self.format_number_placeholder(number, num_format)
		return number.to_s if num_format.nil?

		precision = num_format['precision'].to_i
		thousands_separator = num_format['thousands_separator'].to_s
		decimal_separator = num_format['decimal_separator'].to_s

		# Joining digit groups keeps the separator verbatim, whatever its length
		# or characters.
		digit_groups = number.abs.digits.each_slice(3).map { |digits| digits.reverse.join }
		integer_part = digit_groups.reverse.join(thousands_separator)
		integer_part = "-#{integer_part}" if number.negative?
		return integer_part if precision <= 0

		"#{integer_part}#{decimal_separator}#{'0' * precision}"
	end

	# Compatibility wrapper for callers with one raw token map. Both supported
	# syntaxes still use the central parser and opaque value binding.
	def self.replace_tokens(template, token_map)
		token_source = token_map.is_a?(Hash) ? token_map : {}
		normalised_token_map = token_source.each_with_object({}) do |(raw_key, value), memo|
			key = raw_key.to_s
			next if key.empty?

			memo[key] = placeholder_value(value)
		end
		return template.to_s if normalised_token_map.empty?

		placeholder_template(
			template,
			allowed: normalised_token_map.keys,
			context: 'token replacement'
		).render(normalised_token_map, default_representation: :raw)
	end

	# Builds one parser instance for callers that need partial or structural
	# binding rather than an immediately rendered string.
	def self.placeholder_template(pattern, allowed:, context:, allowed_filters: nil, unknown: Support::PlaceholderTemplate::UNKNOWN_ERROR)
		Support::PlaceholderTemplate.parse(
			pattern,
			allowed: allowed,
			context: context,
			allowed_filters: allowed_filters,
			unknown: unknown
		)
	end

	# Wraps one scalar in the representation-aware placeholder value type.
	def self.placeholder_value(raw, slugified: nil, raw_available: true)
		Support::PlaceholderTemplate::Value.new(
			raw: raw,
			slugified: slugified,
			raw_available: raw_available
		)
	end
end

end
end
end

# frozen_string_literal: true

require 'jekyll'
require 'jekyll-paginate-flow/version'
require 'jekyll-paginate-flow/config/defaults'
require 'jekyll-paginate-flow/config/normaliser'
require 'jekyll-paginate-flow/support/string_array'
require 'jekyll-paginate-flow/support/frontmatter_path'
require 'jekyll-paginate-flow/support/loose_scalar'
require 'jekyll-paginate-flow/support/processed_value'
require 'jekyll-paginate-flow/support/placeholder_template'
require 'jekyll-paginate-flow/utils/core'
require 'jekyll-paginate-flow/utils/logger'
require 'jekyll-paginate-flow/utils/paths'
require 'jekyll-paginate-flow/utils/formatting'
require 'jekyll-paginate-flow/utils/nested_data'
require 'jekyll-paginate-flow/utils/items'
require 'jekyll-paginate-flow/query/parser'
require 'jekyll-paginate-flow/query/filter'
require 'jekyll-paginate-flow/query/sorter'
require 'jekyll-paginate-flow/pagination/paginator'
require 'jekyll-paginate-flow/pagination/pages/pager_support'
require 'jekyll-paginate-flow/pagination/pages/page'
require 'jekyll-paginate-flow/pagination/pages/document'
require 'jekyll-paginate-flow/pagination/pages/shadow_page'
require 'jekyll-paginate-flow/templates/page_template'
require 'jekyll-paginate-flow/templates/document_template'
require 'jekyll-paginate-flow/templates/grouped_index'
require 'jekyll-paginate-flow/templates/variant_expander'
require 'jekyll-paginate-flow/templates/variant_expander/group_indexes'
require 'jekyll-paginate-flow/templates/builder'
require 'jekyll-paginate-flow/pagination/model'
require 'jekyll-paginate-flow/generators/pagination_generator'

module Jekyll
module Plugins
	module PaginateFlow
	end
end
end

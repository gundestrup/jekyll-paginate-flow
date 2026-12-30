# frozen_string_literal: true

RSpec.describe 'Pagination integration: group index routes, order and navigation' do
	# news has two subcategories (three posts), tech has one (one post).
	def grouped_posts
		post_files(4) do |number|
			{ 'category' => %w[news news news tech][number - 1], 'sub' => %w[guides guides reviews guides][number - 1] }
		end
	end

	def build_grouped(template_path: 'shop.md', template_permalink: '/shop/', **overrides, &block)
		pagination = {
			'enabled' => true,
			'items' => 'posts',
			'group' => 'category,sub',
			'group_indexes' => true,
			'permalink' => '{{ category }}/{{ sub }} page/{{ num }}'
		}.merge(overrides)
		files = jekyll_merge(
			grouped_posts,
			jekyll_files do
				file template_path do
					frontmatter('layout' => 'listing', 'title' => 'Shop', 'permalink' => template_permalink, 'pagination' => pagination)
					contents('Template content')
				end
			end
		)
		jekyll_build(default_site, files: files, &block)
	end

	def index_urls(site)
		generated_pagination_pages(site).map { |page| normalise_url_for_match(page.url) }
	end

	def item_urls(page)
		page.pager.to_h['items'].map { |item| normalise_url_for_match(item.url) }
	end

	all_routes = %w[/shop /shop/news /shop/tech /shop/news/guides /shop/news/reviews /shop/tech/guides]

	{
		'canonical placeholders' => '{{ category }}/{{ sub }} page/{{ num }}',
		'filtered canonical placeholders' => '{{ category | slugify }}/{{ sub | slugify }} page/{{ num }}',
		'legacy placeholders' => ':category/:sub page/:num'
	}.each do |label, permalink|
		it "emits every group index with #{label}" do
			build_grouped('permalink' => permalink) do |site|
				expect(index_urls(site)).to match_array(all_routes)
			end
		end
	end

	it 'truncates group routes carried by the template permalink itself' do
		build_grouped('permalink' => 'page/{{ num }}', template_permalink: '/shop/{{ category }}/{{ sub }}/') do |site|
			expect(index_urls(site)).to match_array(all_routes)
			expect(page_by_url(site, '/shop/news/').data.dig('pagination', 'base')).to eq('/shop/news')
		end
	end

	it 'uses the template file route when the template sets no permalink' do
		build_grouped(template_path: 'shop/index.md', template_permalink: nil) do |site|
			expect(index_urls(site)).to match_array(all_routes)
		end
	end

	it 'drops a whole path segment holding a deeper placeholder' do
		build_grouped('permalink' => 'c-:category/s-:sub page/:num') do |site|
			expect(index_urls(site)).to contain_exactly(
				'/shop', '/shop/c-news', '/shop/c-tech', '/shop/c-news/s-guides', '/shop/c-news/s-reviews', '/shop/c-tech/s-guides'
			)
		end
	end

	it 'keeps sibling group indexes distinct when one segment mixes group levels' do
		build_grouped('permalink' => '{{ category }}-{{ sub }} page/{{ num }}') do |site|
			expect(index_urls(site)).to contain_exactly(
				'/shop', '/shop/news', '/shop/tech', '/shop/news-guides', '/shop/news-reviews', '/shop/tech-guides'
			)
		end
	end

	it 'allows sort fields that reference deeper group placeholders' do
		build_grouped('sort' => 'ranks.{{ sub }} asc') do |site|
			expect(index_urls(site)).to match_array(all_routes)
		end
	end

	it 'orders group index items by the configured direction of the group key' do
		build_grouped('sort' => 'category desc, sub desc, title asc') do |site|
			expect(item_urls(page_by_url(site, '/shop/'))).to eq(%w[/shop/tech /shop/news])
			expect(item_urls(page_by_url(site, '/shop/news/'))).to eq(%w[/shop/news/reviews /shop/news/guides])
		end

		build_grouped('sort' => 'title desc') do |site|
			expect(item_urls(page_by_url(site, '/shop/'))).to eq(%w[/shop/news /shop/tech])
		end
	end

	it 'lists each category once in navigation and links to its group index' do
		build_grouped do |site|
			%w[/shop/news/ /shop/news/guides/ /shop/news/reviews/].each do |url|
				category = paginator_groups_payload(page_by_url(site, url)).first
				expect(category['current']).to have_attributes(num: 1, count: 3)
				expect(category['last'].num).to eq(2)
				expect(normalise_url_for_match(category['first'].page.url)).to eq('/shop/news')
				expect(normalise_url_for_match(category['next'].page.url)).to eq('/shop/tech')
			end

			sub = paginator_groups_payload(page_by_url(site, '/shop/news/guides/')).last
			expect(sub['current']).to have_attributes(num: 1, count: 2)
			expect(sub['last'].num).to eq(2)
		end
	end

	it 'lists each category once in navigation without group indexes' do
		build_grouped('group_indexes' => false) do |site|
			category = paginator_groups_payload(page_by_url(site, '/shop/news/reviews/')).first
			expect(category['current']).to have_attributes(num: 1, count: 3)
			expect(category['last'].num).to eq(2)
			expect(normalise_url_for_match(category['next'].page.url)).to eq('/shop/tech/guides')

			# Without a group index, a parent group links to its first subgroup.
			tech = paginator_groups_payload(page_by_url(site, '/shop/tech/guides/')).first
			expect(normalise_url_for_match(tech['previous'].page.url)).to eq('/shop/news/guides')
		end
	end

	it 'applies per-level page sizes by key name over the default' do
		build_grouped('group_indexes' => { 'per_page' => 1, 'levels' => { 'category' => 2 } }) do |site|
			expect(page_by_url(site, '/shop/news/').pager.to_h['total_indexes']).to eq(1)
			expect(page_by_url(site, '/shop/').pager.to_h['total_indexes']).to eq(2)
		end
	end

	it 'applies the root page size over the default' do
		build_grouped('group_indexes' => { 'per_page' => 1, 'levels' => { 'root' => 2 } }) do |site|
			expect(page_by_url(site, '/shop/').pager.to_h['total_indexes']).to eq(1)
			expect(page_by_url(site, '/shop/news/').pager.to_h['total_indexes']).to eq(2)
		end
	end
end

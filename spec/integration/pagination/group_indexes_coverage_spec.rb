# frozen_string_literal: true

RSpec.describe 'Pagination integration: group index coverage' do
	def two_level_posts
		jekyll_merge(
			jekyll_merge(
				post_files(2) { { 'category' => 'news', 'subcategory' => 'guides' } },
				post_files(1, start_day: 3) { { 'category' => 'news', 'subcategory' => 'reviews' } }
			),
			post_files(1, start_day: 4) { { 'category' => 'tech', 'subcategory' => 'guides' } }
		)
	end

	it 'resolves v2 legacy aliases in group-index paths' do
		files = jekyll_merge(
			two_level_posts,
			jekyll_files do
				file 'index.md' do
					frontmatter(
						pagination_template_frontmatter(
							{
								'title' => 'Cats',
								'permalink' => '/v2/',
								'pagination' => {
									'enabled' => true,
									'compatibility' => 'v2',
									'items' => 'posts',
									'group' => 'category,subcategory',
									'permalink' => ':cat/:subcategory page/:num',
									'group_indexes' => true
								}
							}
						)
					)
					contents('x')
				end
			end
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(page_by_url(site, '/v2/news/guides/')).not_to be_nil
			expect(page_by_url(site, '/v2/news/')).not_to be_nil
			expect(page_by_url(site, '/v2/tech/')).not_to be_nil
			index_root = page_by_url(site, '/v2/')
			expect(index_root).not_to be_nil
			expect(index_root.data.dig('pagination', 'group_index')).to eq(true)
		end
	end

	it 'emits group indexes from collection templates' do
		files = jekyll_merge(
			two_level_posts,
			collection_document(
				'products',
				'catalogue.md',
				pagination_template_frontmatter(
					{
						'title' => 'Catalogue',
						'permalink' => '/products/catalogue/',
						'pagination' => {
							'enabled' => true,
							'items' => 'posts',
							'group' => 'category,subcategory',
							'permalink' => ':category/:subcategory page/:num',
							'group_indexes' => true
						}
					}
				),
				'Template content'
			)
		)

		jekyll_build(
			default_site,
			config: {
				'pagination' => {
					'enabled' => true,
					'templates' => { 'location' => 'products' }
				}
			},
			files: files
		) do |site,|
			index_root = document_by_url(site, 'products', '/products/catalogue/')
			expect(index_root).not_to be_nil
			expect(index_root.data.dig('pagination', 'group_index')).to eq(true)

			# Collection templates emit their indexes as documents (self mode).
			index_news = document_by_url(site, 'products', '/products/catalogue/news/')
			expect(index_news).not_to be_nil
			expect(index_news.data.dig('pagination', 'group_index')).to eq(true)
			expect(index_news.pager.to_h['items'].map { |item| normalise_url_for_match(item.url) }).to eq(
				['/products/catalogue/news/guides', '/products/catalogue/news/reviews']
			)
			expect(document_by_url(site, 'products', '/products/catalogue/news/guides/')).not_to be_nil
		end
	end

	it 'emits group indexes from generated templates' do
		jekyll_build(
			default_site,
			config: {
				'pagination' => {
					'enabled' => true,
					'templates' => {
						'generate' => [
							{
								'group' => 'category,subcategory',
								'items' => 'posts',
								'group_indexes' => true,
								'frontmatter' => {
									'layout' => 'autopage_category',
									'permalink' => '/gen/',
									'title' => 'Generated'
								},
								'permalink' => ':category/:subcategory page/:num'
							}
						]
					}
				}
			},
			files: two_level_posts
		) do |site,|
			expect(page_by_url(site, '/gen/news/guides/')).not_to be_nil
			index_news = page_by_url(site, '/gen/news/')
			expect(index_news).not_to be_nil
			expect(index_news.data.dig('pagination', 'group_index')).to eq(true)
			index_root = page_by_url(site, '/gen/')
			expect(index_root).not_to be_nil
			expect(index_root.pager.to_h['items'].map { |item| normalise_url_for_match(item.url) }).to eq(
				['/gen/news', '/gen/tech']
			)
		end
	end

	it 'exposes paginator.groups navigation on group-index pages' do
		files = jekyll_merge(
			two_level_posts,
			jekyll_files do
				file 'index.md' do
					frontmatter(
						pagination_template_frontmatter(
							{
								'title' => 'Nav',
								'permalink' => '/nav/',
								'pagination' => {
									'enabled' => true,
									'items' => 'posts',
									'group' => 'category,subcategory',
									'permalink' => ':category/:subcategory page/:num',
									'group_indexes' => true
								}
							}
						)
					)
					contents('x')
				end
			end
		)

		jekyll_build(default_site, files: files) do |site,|
			leaf = page_by_url(site, '/nav/news/guides/')
			index_news = page_by_url(site, '/nav/news/')

			leaf_groups = paginator_groups_payload(leaf)
			expect(leaf_groups.map { |entry| entry.fetch('key') }).to eq(%w[category subcategory])

			# The intermediate index carries only its own depth's payload and
			# participates in the category navigation set alongside the leaves.
			index_groups = paginator_groups_payload(index_news)
			expect(index_groups.map { |entry| entry.fetch('key') }).to eq(%w[category])
			current = index_groups.first['current']
			expect(current).not_to be_nil
			expect(current.num).to be_positive
			expect(index_groups.first['first']).not_to be_nil
			expect(index_groups.first['last']).not_to be_nil
		end
	end

	it 'binds prefix placeholders and preserves deeper placeholders in intermediate index titles' do
		files = jekyll_merge(
			two_level_posts,
			jekyll_files do
				file 'index.md' do
					frontmatter(
						pagination_template_frontmatter(
							{
								'title' => 'Cat {{ category }} — Sub {{ subcategory }}',
								'permalink' => '/t/',
								'pagination' => {
									'enabled' => true,
									'items' => 'posts',
									'group' => 'category,subcategory',
									'permalink' => ':category/:subcategory page/:num',
									'group_indexes' => true
								}
							}
						)
					)
					contents('x')
				end
			end
		)

		jekyll_build(default_site, files: files) do |site,|
			leaf = page_by_url(site, '/t/news/guides/')
			expect(leaf.data['title']).to eq('Cat news — Sub guides')

			index_news = page_by_url(site, '/t/news/')
			expect(index_news.data['title']).to eq('Cat news — Sub {{ subcategory }}')
		end
	end
end

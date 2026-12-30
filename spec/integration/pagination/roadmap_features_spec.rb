# frozen_string_literal: true

RSpec.describe 'Pagination integration: roadmap features' do
	def listing_template(path, pagination)
		jekyll_files do
			file path do
				frontmatter(
					pagination_template_frontmatter(
						{
							'title' => 'Listing',
							'permalink' => '/listing/',
							'pagination' => pagination
						}
					)
				)
				contents('Template content')
			end
		end
	end

	it 'consumes a template with zero items when empty is false' do
		files = jekyll_merge(
			post_files(0),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'empty' => false
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(page_by_url(site, '/listing/')).to be_nil
			expect(generated_pagination_pages(site)).to be_empty
		end
	end

	it 'still emits an empty first index when empty is true' do
		files = jekyll_merge(
			post_files(0),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'empty' => true
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			index_page = page_by_url(site, '/listing/')
			expect(index_page).not_to be_nil
			expect(paginator_item_titles(index_page)).to eq([])
		end
	end

	it 'routes page one through page_templates.page1.permalink' do
		files = jekyll_merge(
			post_files(3),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 2,
					'permalink' => 'page/{{ num }}',
					'page_templates' => {
						'page1' => { 'permalink' => 'page/{{ num }}' }
					}
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			page_one = page_by_url(site, '/listing/page/1/')
			page_two = page_by_url(site, '/listing/page/2/')
			expect(page_one).not_to be_nil
			expect(page_two).not_to be_nil
			expect(paginator_index_number(page_one)).to eq(1)
			expect(paginator_reference_number(page_one, 'next')).to eq(2)
		end
	end

	it 'supports zigzag reordering via asc:zigzag' do
		files = jekyll_merge(
			post_files(5),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 10,
					'sort' => 'title asc:zigzag'
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			index_page = page_by_url(site, '/listing/')
			expect(paginator_item_titles(index_page)).to eq(['Post 01', 'Post 05', 'Post 02', 'Post 04', 'Post 03'])
		end
	end

	it 'supports cyclic reordering via asc:cyclic' do
		files = jekyll_merge(
			post_files(5),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 10,
					'sort' => 'title asc:cyclic'
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			index_page = page_by_url(site, '/listing/')
			expect(paginator_item_titles(index_page)).to eq(['Post 03', 'Post 04', 'Post 05', 'Post 01', 'Post 02'])
		end
	end

	it 'supports frequency ordering via asc:frequency' do
		files = jekyll_merge(
			jekyll_merge(
				post_files(3) { { 'audience' => 'devs' } },
				post_files(2, start_day: 10) { { 'audience' => 'users' } }
			),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 10,
					'sort' => 'audience asc:frequency'
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			index_page = page_by_url(site, '/listing/')
			expect(paginator_item_titles(index_page)).to eq(['Post 01', 'Post 02', 'Post 03', 'Post 01', 'Post 02'])
		end
	end

	it 'paginates one template several times when pagination is a list' do
		files = jekyll_merge(
			jekyll_merge(
				post_files(3) { { 'audience' => 'devs' } },
				post_files(2, start_day: 10) { { 'audience' => 'users' } }
			),
			listing_template(
				'index.md',
				[
					{
						'enabled' => true,
						'items' => 'posts',
						'filters' => { 'audience' => 'devs' },
						'per_page' => 5,
						'sort' => 'title asc',
						'permalink' => 'devs/{{ num }}'
					},
					{
						'enabled' => true,
						'items' => 'posts',
						'filters' => { 'audience' => 'users' },
						'per_page' => 5,
						'sort' => 'title asc',
						'permalink' => 'users/{{ num }}'
					}
				]
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			devs_page = page_by_url(site, '/listing/')
			users_page = page_by_url(site, '/listing/users/1/')
			expect(devs_page).not_to be_nil
			expect(users_page).not_to be_nil
			expect(paginator_item_titles(devs_page)).to eq(['Post 01', 'Post 02', 'Post 03'])
			expect(paginator_item_titles(users_page)).to eq(['Post 01', 'Post 02'])
		end
	end

	it 'skips disabled entries in a pagination list' do
		files = jekyll_merge(
			post_files(2),
			listing_template(
				'index.md',
				[
					{ 'enabled' => false, 'items' => 'posts', 'permalink' => 'skip/{{ num }}' },
					{ 'enabled' => true, 'items' => 'posts', 'per_page' => 5, 'permalink' => 'keep/{{ num }}' }
				]
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			# Only the enabled set paginates; as the first enabled set it may
			# retain the template route for its page one.
			expect(page_by_url(site, '/listing/skip/1/')).to be_nil
			expect(page_by_url(site, '/listing/')).not_to be_nil
		end
	end

	it 'derives numbered page-one routes for later sets without a page1 permalink' do
		files = jekyll_merge(
			post_files(2),
			listing_template(
				'index.md',
				[
					{ 'enabled' => true, 'items' => 'posts', 'per_page' => 5 },
					{ 'enabled' => true, 'items' => 'posts', 'per_page' => 1 }
				]
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			# First set keeps the template route; the second set falls back to
			# its numbered `permalink` for page one so routes never collide.
			expect(page_by_url(site, '/listing/')).not_to be_nil
			expect(page_by_url(site, '/listing/1/')).not_to be_nil
			expect(page_by_url(site, '/listing/2/')).not_to be_nil
		end
	end

	it 'consumes the template when filters remove every item and empty is false' do
		files = jekyll_merge(
			post_files(3),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'filters' => { 'missing_key' => 'never' },
					'empty' => false
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(page_by_url(site, '/listing/')).to be_nil
			expect(generated_pagination_pages(site)).to be_empty
		end
	end

	it 'applies num_format end-to-end on generated page titles but not permalinks' do
		files = jekyll_merge(
			post_files(3),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 2,
					'title' => 'Page {{ num }}',
					'num_format' => { 'thousands_separator' => '.', 'decimal_separator' => ',', 'precision' => 2 }
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			page_two = generated_pagination_pages(site).find { |page| paginator_index_number(page) == 2 }
			expect(page_two).not_to be_nil
			expect(page_two.data['title']).to eq('Page 2,00')
			expect(normalise_url_for_match(page_two.url)).to eq('/listing/2')
		end
	end

	it 'raises a config error for an unknown num_format preset' do
		files = jekyll_merge(
			post_files(1),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'num_format' => 'klingon'
				}
			)
		)

		expect do
			jekyll_build(default_site, files: files) { |_site,| }
		end.to raise_error(JekyllTestHarness::SiteBuildError, /num_format/)
	end

	it 'reorders descending sorts with desc:zigzag' do
		files = jekyll_merge(
			post_files(5),
			listing_template(
				'index.md',
				{
					'enabled' => true,
					'items' => 'posts',
					'per_page' => 10,
					'sort' => 'title desc:zigzag'
				}
			)
		)

		jekyll_build(default_site, files: files) do |site,|
			index_page = page_by_url(site, '/listing/')
			expect(paginator_item_titles(index_page)).to eq(['Post 05', 'Post 01', 'Post 04', 'Post 02', 'Post 03'])
		end
	end
end

# frozen_string_literal: true

RSpec.describe 'Pagination integration: templates whose own URL is an .html file' do
	def template_files(path, permalink, pagination)
		frontmatter_data = { 'layout' => 'listing', 'title' => 'Shop', 'pagination' => { 'enabled' => true, 'items' => 'posts' }.merge(pagination) }
		frontmatter_data['permalink'] = permalink unless permalink.nil?
		jekyll_merge(
			post_files(3) { |number| { 'category' => %w[news news tech][number - 1] } },
			jekyll_files do
				file path do
					frontmatter(frontmatter_data)
					contents('Template content')
				end
			end
		)
	end

	def urls(items)
		items.select { |item| item.data.dig('pagination', 'index') }.map { |item| normalise_url_for_match(item.url) }
	end

	{
		'without a permalink' => ['shop.md', nil, '/shop.html', '/shop'],
		'with an explicit .html permalink' => ['any.md', '/store/list.html', '/store/list.html', '/store/list'],
		'with an explicit index.html permalink' => ['any.md', '/store/index.html', '/store/index.html', '/store']
	}.each do |label, (path, permalink, first_url, base)|
		it "keeps page one and nests later pages beside it #{label}" do
			files = template_files(path, permalink, 'per_page' => 2)

			jekyll_build(default_site, files: files) do |site, output|
				expect(urls(site.pages)).to contain_exactly(first_url, "#{base}/2")

				page_two = page_by_url(site, "#{base}/2")
				expect(page_two.data['pagination']).to include('base' => base, 'path' => '2')
				expect(paginator_reference_url(page_two, 'prev')).to eq(first_url)
				expect(page_by_url(site, first_url).data['pagination']).to include('base' => base, 'path' => '')
				expect(output_file?(output, first_url.delete_prefix('/'))).to be(true)
				expect(output_file?(output, "#{base.delete_prefix('/')}/2.html")).to be(true)
			end
		end
	end

	it 'keeps dots that are not an HTML extension' do
		files = template_files('any.md', '/release/v1.2/', 'per_page' => 2)

		jekyll_build(default_site, files: files) do |site,|
			expect(urls(site.pages)).to contain_exactly('/release/v1.2', '/release/v1.2/2')
		end
	end

	it 'nests group routes and group indexes beside the template file' do
		files = template_files(
			'shop.md', nil,
			'per_page' => 1, 'group' => 'category', 'group_indexes' => true, 'permalink' => '{{ category }} page/{{ num }}'
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(urls(site.pages)).to contain_exactly(
				'/shop.html', '/shop/page/2', '/shop/news', '/shop/news/page/2', '/shop/tech'
			)
			expect(page_by_url(site, '/shop/news/page/2').data['pagination']).to include('base' => '/shop', 'path' => 'news/page/2')
		end
	end

	it 'supports group placeholders inside an .html template permalink' do
		files = template_files('any.md', '/shop/{{ category }}.html', 'per_page' => 1, 'group' => 'category')

		jekyll_build(default_site, files: files) do |site,|
			expect(urls(site.pages)).to contain_exactly('/shop/news.html', '/shop/news/2', '/shop/tech.html')
		end
	end

	it 'applies to collection templates' do
		data = pagination_template_frontmatter({ 'permalink' => '/products/list.html', 'pagination' => { 'enabled' => true, 'items' => 'posts', 'per_page' => 2 } })
		files = jekyll_merge(post_files(3), collection_document('products', 'list.md', data, 'Body'))
		config = { 'pagination' => { 'enabled' => true, 'templates' => { 'location' => 'products' } } }

		jekyll_build(default_site, config: config, files: files) do |site,|
			expect(urls(site.collections['products'].docs + site.pages)).to contain_exactly('/products/list.html', '/products/list/2')
		end
	end

	it 'applies in v2 compatibility mode' do
		files = template_files('shop.md', nil, 'compatibility' => 'v2', 'per_page' => 2, 'permalink' => 'page/:num/')

		jekyll_build(default_site, files: files) do |site,|
			expect(urls(site.pages)).to contain_exactly('/shop.html', '/shop/page/2')
		end
	end

	it 'leaves root-relative v1 paginate paths unchanged' do
		files = template_files('shop.md', nil, 'compatibility' => 'v1', 'per_page' => 2, 'permalink' => '/archive/page:num/')

		jekyll_build(default_site, files: files) do |site,|
			expect(urls(site.pages)).to contain_exactly('/shop.html', '/archive/page2')
		end
	end
end

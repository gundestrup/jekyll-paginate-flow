# frozen_string_literal: true

RSpec.describe 'Pagination integration: multiple paginations per template' do
	def set(overrides = {})
		{ 'enabled' => true, 'items' => 'posts', 'sort' => 'title asc' }.merge(overrides)
	end

	def site_files(posts, sets, frontmatter_overrides = {})
		data = pagination_template_frontmatter({ 'permalink' => '/listing/' }.merge(frontmatter_overrides))
		data['pagination'] = sets
		jekyll_merge(
			posts,
			jekyll_files do
				file 'index.md' do
					frontmatter(data)
					contents('Template content')
				end
			end
		)
	end

	def pagination_urls(site)
		site.pages.select { |page| page.data['pagination'] }.map { |page| normalise_url_for_match(page.url) }
	end

	it 'fails the build instead of letting two sets overwrite the same numbered page' do
		files = site_files(post_files(4), [set('per_page' => 2), set('per_page' => 1)])

		expect { jekyll_build(default_site, files: files) { |_site,| } }.to raise_error(
			JekyllTestHarness::SiteBuildError,
			%r{pagination list entries 1 and 2 .*/listing/2.*distinct `permalink`}m
		)
	end

	it 'fails the build when two later sets share a derived page-one route' do
		files = site_files(post_files(1), [set, set, set])

		expect { jekyll_build(default_site, files: files) { |_site,| } }.to raise_error(
			JekyllTestHarness::SiteBuildError,
			/pagination list entries 2 and 3/
		)
	end

	it 'does not leak the first set page-one title or permalink into later sets' do
		page_one = { 'title' => 'First: {{ title }}', 'permalink' => 'a/{{ num }}' }
		files = site_files(
			post_files(2),
			[set('permalink' => 'a/{{ num }}', 'page_templates' => { 'page1' => page_one }), set('permalink' => 'b/{{ num }}')]
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(pagination_urls(site)).to contain_exactly('/listing/a/1', '/listing/b/1')
			expect(page_by_url(site, '/listing/a/1').data['title']).to eq('First: Listing')
			expect(page_by_url(site, '/listing/b/1').data['title']).to eq('Listing')
		end
	end

	it 'leaves the retained page one of the first set untouched by later sets' do
		files = site_files(post_files(2), [set('per_page' => 7), set('per_page' => 1, 'permalink' => 'b/{{ num }}')])

		jekyll_build(default_site, files: files) do |site,|
			pagination = page_by_url(site, '/listing/').data['pagination']
			expect(pagination).to include('index' => true, 'per_page' => 7)
			expect(pagination).not_to have_key('enabled')
		end
	end

	it 'routes a later set from the template route when the first set is grouped' do
		posts = post_files(2) { |number| { 'category' => "c#{number}" } }
		files = site_files(
			posts,
			[set('group' => 'category', 'permalink' => 'g/{{ category }} {{ num }}'), set('permalink' => 'all/{{ num }}')]
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(pagination_urls(site)).to contain_exactly('/listing/g/c1', '/listing/g/c2', '/listing/all/1')
		end
	end

	it 'consumes the source template when only a later set emits pages' do
		files = site_files(
			post_files(2),
			[set('group' => 'missing', 'permalink' => 'g/{{ missing }} {{ num }}'), set('permalink' => 'b/{{ num }}')]
		)

		jekyll_build(default_site, files: files) do |site,|
			expect(page_by_url(site, '/listing/')).to be_nil
			expect(pagination_urls(site)).to eq(['/listing/b/1'])
		end
	end

	it 'keeps later sets isolated for collection templates too' do
		data = pagination_template_frontmatter({ 'permalink' => '/products/list/' })
		data['pagination'] = [
			set('page_templates' => { 'page1' => { 'title' => 'First: {{ title }}' } }),
			set('permalink' => 'b/{{ num }}')
		]
		files = jekyll_merge(post_files(1), collection_document('products', 'list.md', data, 'Body'))
		config = { 'pagination' => { 'enabled' => true, 'templates' => { 'location' => 'products' } } }

		jekyll_build(default_site, config: config, files: files) do |site,|
			expect(document_by_url(site, 'products', '/products/list/').data['title']).to eq('First: Listing')
			expect(document_by_url(site, 'products', '/products/list/b/1').data['title']).to eq('Listing')
		end
	end

	it 'keeps group navigation separate between two grouped sets' do
		posts = post_files(2) { |number| { 'category' => "c#{number}" } }
		files = site_files(
			posts,
			[
				set('group' => 'category', 'permalink' => 'g/{{ category }} {{ num }}'),
				set('group' => 'category', 'permalink' => 'h/{{ category }} p/{{ num }}')
			]
		)

		jekyll_build(default_site, files: files) do |site,|
			group = paginator_group_payload(page_by_url(site, '/listing/h/c1/p/1'))
			expect(group['last'].num).to eq(2)
			expect(normalise_url_for_match(group['next'].page.url)).to eq('/listing/h/c2/p/1')
		end
	end
end

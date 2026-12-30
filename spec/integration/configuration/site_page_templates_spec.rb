# frozen_string_literal: true

RSpec.describe 'Configuration integration: site-level page_templates' do
	let(:site_page_templates) do
		{ 'page1' => { 'permalink' => 'page/{{ num }}' }, 'page2' => { 'title' => 'Site {{ num }}' } }
	end

	def build_with(site_page_templates, template_pagination = {}, site_overrides = {}, &block)
		pagination = { 'enabled' => true, 'items' => 'posts', 'per_page' => 1, 'permalink' => 'page/{{ num }}' }.merge(template_pagination)
		files = jekyll_merge(
			post_files(2),
			jekyll_files do
				file 'index.md' do
					frontmatter('layout' => 'listing', 'title' => 'Listing', 'permalink' => '/listing/', 'pagination' => pagination)
					contents('Template content')
				end
			end
		)
		config = { 'pagination' => { 'enabled' => true, 'page_templates' => site_page_templates }.merge(site_overrides) }
		jekyll_build(default_site, config: config, files: files, &block)
	end

	it 'inherits site overrides in templates' do
		build_with(site_page_templates) do |site|
			expect(page_by_url(site, '/listing/')).to be_nil
			expect(page_by_url(site, '/listing/page/1/').data['title']).to eq('Listing')
			expect(page_by_url(site, '/listing/page/2/').data['title']).to eq('Site 2')
		end
	end

	it 'merges template page_templates over site overrides field by field' do
		build_with(site_page_templates, 'page_templates' => { 'page1' => { 'title' => 'Mine' } }) do |site|
			expect(page_by_url(site, '/listing/page/1/').data['title']).to eq('Mine')
			expect(page_by_url(site, '/listing/page/2/').data['title']).to eq('Site 2')
		end
	end

	it 'lets a template title win over the inherited page2 title' do
		build_with(site_page_templates, 'title' => 'Local {{ num }}') do |site|
			expect(page_by_url(site, '/listing/page/2/').data['title']).to eq('Local 2')
		end
	end

	it 'inherits site overrides in generated templates' do
		generated = {
			'templates' => {
				'generate' => [
					{ 'items' => 'posts', 'per_page' => 1, 'permalink' => 'page/{{ num }}', 'frontmatter' => { 'title' => 'Gen', 'permalink' => '/gen/' } }
				]
			}
		}
		build_with(site_page_templates, {}, generated) do |site|
			expect(page_by_url(site, '/gen/page/1/')).not_to be_nil
			expect(page_by_url(site, '/gen/page/2/').data['title']).to eq('Site 2')
		end
	end
end

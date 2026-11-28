# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Empty catalog directories', type: :request do
  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english) }
  let(:missing) { 'DELTA_EMPTY_NONEXISTENT_9999' }

  before do
    create(:organization_membership, user: administrator, organization:)
    create(:user_role, user: administrator, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in administrator
  end

  it 'hides sort and pagination when no matching rows exist and uses the sidebar SVG' do
    cases = [
      [admin_products_path(search: missing), '.products-directory .catalog-list-empty-state',
       :products, '.products-directory-sort'],
      [admin_languages_path(search: missing), '.languages-empty', :languages, '.languages-directory-sort'],
      [admin_promotions_path(search: missing), '.promotion-directory-empty', :promotions,
       '.promotion-directory-sort'],
      [admin_units_of_measure_path(search: missing), '.catalog-list-empty-state', :units_of_measure,
       '.catalog-list-mobile-sort'],
      [admin_price_lists_path(search: missing), '.catalog-list-empty-state', :price_lists,
       '.catalog-list-mobile-sort']
    ]

    cases.each do |url, empty_selector, icon, sort_selector|
      get url
      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      empty = document.at_css(empty_selector)
      expect(empty).to be_present, "Missing empty state at #{url}"
      icon_id = icon.to_s.dasherize
      empty_svg = empty.at_css("svg[data-sidebar-icon='#{icon_id}']")
      sidebar_svg = document.at_css("#adminSidebar svg[data-sidebar-icon='#{icon_id}']")
      expect(empty_svg).to be_present, "Missing matching empty SVG for #{icon}"
      expect(sidebar_svg).to be_present, "Missing sidebar SVG for #{icon}"
      expect(empty_svg.inner_html).to eq(sidebar_svg.inner_html)
      expect(document.at_css(sort_selector)).to be_nil
      expect(document.at_css('.catalog-list-pagination')).to be_nil
    end
  end

  it 'hides the category mobile sorter when search has no matching rows' do
    get admin_categories_path(search: missing)

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    sort = document.at_css('[data-categories-sort-control]')
    expect(sort).to be_present
    expect(sort['hidden']).not_to be_nil
    expect(sort['class']).to include('hidden')
    expect(document.at_css('.categories-empty-state svg[data-sidebar-icon="categories"]')).to be_present
    expect(document.at_css('.catalog-list-pagination')).to be_nil
  end

  it 'restores sorting when product rows are available' do
    create(:product, organization:, name: 'Available product', code: 'AVAILABLE-EMPTY-STATE')

    get admin_products_path(search: 'AVAILABLE-EMPTY-STATE')

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.products-directory-sort')).to be_present
    expect(document.at_css('.products-directory tbody tr')).to be_present
  end
end

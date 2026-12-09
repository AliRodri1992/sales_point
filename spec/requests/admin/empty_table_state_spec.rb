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
      [admin_units_of_measure_path(search: missing), '.promotion-directory-empty', :units_of_measure,
       '.promotion-directory-sort'],
      [admin_price_lists_path(search: missing), '.catalog-list-empty-state', :price_lists,
       '.promotion-directory-sort']
    ]

    cases.each do |url, empty_selector, icon, sort_selector|
      get url
      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      empty = document.at_css(empty_selector)
      expect(empty).to be_present, "Missing empty state at #{url}"
      expect(empty['data-directory-state']).to be_in(%w[initial_empty no_matches])
      expect(empty['class'].split).to include('catalog-list-empty-state')
      expect(empty.at_css('.catalog-list-empty-icon svg')).to be_present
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
    create(:category, organization:, name: 'Existing category', code: 'existing_cat')
    get admin_categories_path(search: missing)

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.categories-directory .promotion-directory-sort')).to be_nil
    expect(document.at_css('.categories-empty-state svg[data-sidebar-icon="categories"]')).to be_present
    expect(document.at_css('.catalog-list-pagination')).to be_nil
  end

  it 'hides the filter panel before a catalog has its first record' do
    cases = [
      [admin_categories_path, 'section[aria-labelledby="categories-filter-title"]', '.categories-empty-state'],
      [admin_products_path, '.products-filter-panel', '.catalog-list-empty-state'],
      [admin_units_of_measure_path, '.catalog-list-filter-panel', '.promotion-directory-empty'],
      [admin_promotions_path, '.promotion-directory-filters', '.promotion-directory-empty'],
      [admin_price_lists_path, '.promotion-directory-filters', '.catalog-list-empty-state']
    ]

    cases.each do |url, filter_selector, empty_selector|
      get url
      expect(response).to have_http_status(:ok), url
      document = Nokogiri::HTML(response.body)
      expect(document.at_css(empty_selector)).to be_present, url
      expect(document.at_css(filter_selector)).to be_nil, url
      expect(document.at_css('.catalog-list-pagination')).to be_nil, url
    end
  end

  it 'keeps filtering available when an existing catalog has zero search matches' do
    create(:category, organization:, name: 'Existing category', code: 'existing_cat')
    get admin_categories_path(search: missing)

    document = Nokogiri::HTML(response.body)
    expect(document.at_css('section[aria-labelledby="categories-filter-title"]')).to be_present
    expect(document.at_css('.categories-empty-state[data-directory-state="no_matches"]')).to be_present
    filter = document.at_css('section[aria-labelledby="categories-filter-title"]')
    expect(filter.at_css('[data-turbo-submits-with]')).to be_present
    expect(document.at_css('.categories-directory .promotion-directory-sort')).to be_nil
    expect(document.at_css('.catalog-list-pagination')).to be_nil
  end

  it 'adds and removes category filters when the first and last record change through Turbo' do
    get admin_categories_path
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#categories_filters section[aria-labelledby="categories-filter-title"]')).to be_nil

    post admin_categories_path(format: :turbo_stream),
         params: { category: { name: 'First category', code: 'first_category' } }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('target="categories_filters"', 'categories-filter-title')

    category = organization.categories.find_by!(code: 'first_category')
    delete admin_category_path(category, format: :turbo_stream)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('target="categories_filters"')
    expect(response.body).not_to include('categories-filter-title')
  end

  it 'distinguishes initial inventory from an unsuccessful search' do
    get admin_inventory_overview_path
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('[data-directory-state="initial_empty"]')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_nil

    branch = create(:branch, organization:)
    create(:inventory, organization:, branch:)
    get admin_inventory_overview_path, params: { search: missing }

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('[data-directory-state="no_matches"] a')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_present
    expect(document.at_css('.promotion-directory-sort')).to be_nil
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

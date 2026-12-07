require 'rails_helper'

RSpec.describe 'Catalog pagination links', type: :request do
  include Devise::Test::IntegrationHelpers

  let!(:user) { create(:user, :english, status: 'active') }
  let!(:organization) { create(:organization) }
  let!(:role) { create(:system_role, :system) }
  let!(:categories_permission) { create(:permission, code: 'categories.access') }
  let!(:products_permission) { create(:permission, code: 'products.access') }

  before do
    create(:user_role, user:, system_role: role)
    create(:system_role_permission, system_role: role, permission: categories_permission)
    create(:system_role_permission, system_role: role, permission: products_permission)
    create_list(:category, 12)
    create(:organization_membership, user:, organization:)
    create_list(:product, 12, organization:)
    GranularPermissionCatalog.sync!
    codes = %w[categories products].product(GranularPermissionCatalog::ACTIONS).map { |parts| parts.join('.') }
    Permission.where(code: codes).find_each do |permission|
      SystemRolePermission.find_or_create_by!(system_role: role, permission:)
    end
    sign_in user
  end

  after { sign_out user }

  def expect_pagination_labels(body, frame)
    document = Nokogiri::HTML(body)
    links = document.css("nav.catalog-list-pagination-links a[data-turbo-frame='#{frame}']")
    labels = links.map { |link| link['aria-label'].presence || link.text.strip }

    expect(labels).to include('2', '3', 'Next')
    expect(labels).not_to include('')
  end

  def active_page(body)
    body[%r{<span class="[^"]*bg-emerald-600[^"]*"[^>]*aria-current="page"[^>]*>([^<]*)</span>}, 1]
  end

  it 'labels every categories page link' do
    get admin_categories_path(per_page: 5)

    expect_pagination_labels(response.body, 'categories_list')
  end

  it 'uses the same arrow pagination as promotions and preserves search and sorting' do
    get admin_products_path(per_page: 5, sort: 'products.price', direction: 'desc', status: 'active')

    document = Nokogiri::HTML(response.body)
    navigation = document.at_css('nav.catalog-list-pagination-links')
    expect(navigation).to be_present
    expect(navigation.css('a[data-turbo-frame="_top"]').map { |node| node.text.strip }).to include('2', '3')
    expect(navigation.at_css('span.promotion-pagination-arrow[aria-label="Previous"]')).to be_present

    next_link = navigation.at_css('a.promotion-pagination-arrow[aria-label="Next"]')
    expect(next_link).to be_present
    query = Rack::Utils.parse_query(URI.parse(next_link['href']).query)
    expect(query).to include('page' => '2', 'per_page' => '5',
                             'sort' => 'products.price', 'direction' => 'desc', 'status' => 'active')

    get admin_products_path(per_page: 5, page: 2)
    middle = Nokogiri::HTML(response.body).at_css('nav.catalog-list-pagination-links')
    expect(middle.at_css('a.promotion-pagination-arrow[aria-label="Previous"]')).to be_present
    expect(middle.at_css('a.promotion-pagination-arrow[aria-label="Next"]')).to be_present
  end

  it 'marks the current categories page' do
    get admin_categories_path(per_page: 5)
    expect(active_page(response.body)).to eq('1')

    get admin_categories_path(per_page: 5, page: 2)
    expect(active_page(response.body)).to eq('2')
  end

  it 'omits pagination and rows per page when category and product filters return no data' do
    [admin_categories_path, admin_products_path].each do |path|
      get path, params: { search: 'delta_pos_no_matching_catalog_record_zzz' }

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('.catalog-list-empty-state')).to be_present
      expect(document.at_css('footer.catalog-list-pagination')).to be_nil
      expect(document.at_css('select[name="per_page"]')).to be_nil
    end
  end

  it 'marks the current products page' do
    get admin_products_path(per_page: 5)
    expect(active_page(response.body)).to eq('1')

    get admin_products_path(per_page: 5, page: 2)
    expect(active_page(response.body)).to eq('2')
  end
end

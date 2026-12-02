# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin sidebar', type: :request do
  let(:user) { create(:user) }
  let(:role) { create(:system_role, :system, name: 'ZZZ Catalog reader', code: 'catalog_reader') }

  let(:permission_codes) { %w[products.access products.index] }

  before do
    create(:organization_membership, user:)
    create(:user_role, user:, system_role: role)
    permission_codes.each do |code|
      permission = create(:permission, code:)
      create(:system_role_permission, system_role: role, permission:)
    end
    sign_in user
  end

  context 'with access only to taxes' do
    let(:permission_codes) { %w[taxes.access taxes.index] }

    it 'opens Settings with Taxes as the current destination' do
      get admin_taxes_path

      expect(response).to have_http_status(:ok)
      sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
      active_groups = sidebar.css('details[open][data-section-active="true"]')
      expect(active_groups.length).to eq(1)
      expect(active_groups.first.at_css('summary [data-sidebar-icon="settings"]')).to be_present
      expect(active_groups.first.css('a').pluck('href')).to eq([admin_taxes_path])
      expect(sidebar.css('a[aria-current="page"]').pluck('href')).to eq([admin_taxes_path])
    end
  end

  describe 'sidebar navigation accessibility' do
    it 'renders the collapsed navigation with persistent accessible link names' do
      user.update!(sidebar_collapsed: true)
      get admin_dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="adminSidebar"')
      expect(response.body).to include('sidebar-collapsed')
      expect(response.body).to match(/href="[^"]*"[^>]*aria-label="[^"]+"/)
    end

    it 'does not offer inactive Sales and Inventory flyout groups' do
      get admin_dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('data-sidebar-icon="inventory"')
      expect(response.body).not_to include('data-sidebar-icon="sales"')
      expect(response.body).to include(admin_products_path)
    end
  end

  it 'exposes one accessible navigation landmark name' do
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#adminSidebar')['aria-labelledby']).to eq('adminSidebarNavigationLabel')
    expect(doc.at_css('#adminSidebarNavigationLabel')).to be_present
    expect(doc.at_css('#adminSidebar')['aria-label']).to be_present
  end

  it 'renders the official Delta POS favicon and sidebar brand' do
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#adminSidebar .sidebar-brand-mark')['src']).to include('delta-pos-favicon')
    expect(doc.at_css('link[rel="icon"]')['href']).to include('delta-pos-favicon')
  end

  it 'shows the actual active role in both account menus' do
    role = create(:system_role, :system, name: 'Supervisor', code: 'supervisor')
    create(:user_role, user:, system_role: role)
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#sidebarUserMenu').text).to include('Supervisor')
    expect(doc.at_css('#userMenu').text).to include('Supervisor')
  end

  it 'provides the same account actions in both menus without keyboard-trapping unavailable options' do
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.css('#adminSidebar [aria-disabled="true"][tabindex="0"]')).to be_empty
    expect(doc.css('#sidebarUserMenu a[href]').pluck('href')).to include(admin_guide_path)
    expect(doc.css('#userMenu a[href]').pluck('href')).to include(admin_guide_path)
  end

  it 'uses one normalized icon family for navigation' do
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#adminSidebar nav svg[data-sidebar-icon="dashboard"]')).to be_present
    expect(doc.at_css('#adminSidebar nav svg[data-sidebar-icon="catalogs"]')).to be_present
  end

  it 'omits Commercial when the user only lists Products' do
    get admin_dashboard_path

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar.at_css('svg[data-sidebar-icon="commercial"]')).to be_nil
  end

  it 'renders Commercial as a standalone section with only its authorized direct link' do
    %w[price_lists.access price_lists.index].each do |code|
      permission = create(:permission, code:)
      create(:system_role_permission, system_role: role, permission:)
    end

    get admin_price_lists_path

    expect(response).to have_http_status(:ok)
    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    group = sidebar.at_css('#sidebarCommercial')
    expect(group).to be_present
    expect(group['data-section-active']).to eq('true')
    expect(group.at_css('#sidebarCommercialLabel').text.strip).to eq(
      I18n.t('admin.shared.sidebar.commercial')
    )
    expect(group.at_css('[role="group"]')['aria-labelledby']).to eq('sidebarCommercialLabel')
    expect(group.at_css('summary, details, .sidebar-submenu')).to be_nil
    expect(group.at_css("a[href='#{admin_price_lists_path}']")['aria-current']).to eq('page')
    expect(group.at_css("a[href='#{admin_promotions_path}']")).to be_nil
    expect(group.at_css("a[href='#{admin_products_path}']")).to be_nil
  end

  it 'highlights only the current catalog or commercial destination' do
    %w[price_lists.access price_lists.index promotions.access promotions.index].each do |code|
      permission = create(:permission, code:)
      create(:system_role_permission, system_role: role, permission:)
    end

    [admin_products_path, admin_price_lists_path, admin_promotions_path].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
      expect(sidebar.css('nav a[aria-current="page"]').pluck('href')).to eq([path])

      if path == admin_products_path
        expect(sidebar.css('nav details[data-section-active="true"] > .sidebar-submenu a[aria-current="page"]')
                      .pluck('href')).to eq([path])
        expect(sidebar.at_css('#sidebarCommercial')['data-section-active']).to eq('false')
      else
        expect(sidebar.at_css('#sidebarCommercial')['data-section-active']).to eq('true')
        expect(sidebar.at_css("#sidebarCommercial a[aria-current='page']")['href']).to eq(path)
        expect(sidebar.css('nav details[data-section-active="true"]')).to be_empty
      end
    end
  end

  it 'keeps commercial references contextual on the product detail' do
    %w[products.show price_lists.access price_lists.index promotions.access promotions.index].each do |code|
      permission = create(:permission, code:)
      create(:system_role_permission, system_role: role, permission:)
    end
    organization = user.organization_memberships.first.organization
    product = create(:product, organization:)

    get admin_products_path
    content = Nokogiri::HTML(response.body).at_css('#adminDashboardContent')
    expect(content.at_css("a[href='#{admin_price_lists_path}']")).to be_nil
    expect(content.at_css("a[href='#{admin_promotions_path}']")).to be_nil

    get admin_product_path(product)
    expect(response).to have_http_status(:ok)
    content = Nokogiri::HTML(response.body).at_css('#adminDashboardContent')
    expect(content.at_css("a[href='#{admin_price_lists_path(product_id: product.id)}']")).to be_present
    expect(content.at_css("a[href='#{admin_promotions_path(product_id: product.id)}']")).to be_present
    expect(content.at_css('[data-controller="product-quote"]')).to be_present
  end

  describe 'topbar accessibility regressions' do
    it 'provides a controlled account and notifications dropdown' do
      get admin_dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('aria-controls="userMenu"')
      expect(response.body).to include('aria-controls="notificationsMenu"')
    end

    it 'removes the nonfunctional user settings button' do
      get admin_dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('cog-6-tooth')
      expect(response.body).to include(admin_profile_path)
    end
  end

  it 'provides a stable main-content target for the mobile drawer' do
    get admin_dashboard_path

    doc = Nokogiri::HTML(response.body)
    expect(doc.at_css('#adminDashboardContent')).to be_present
    expect(doc.at_css('#adminSidebar')).to be_present
    expect(doc.at_css('#sidebarOverlay')).to be_present
  end

  describe 'PATCH /admin/sidebar' do
    it 'collapses the sidebar when the parameter is true' do
      patch admin_sidebar_path, params: { sidebar_collapsed: 'true' }

      expect(response).to have_http_status(:ok)
      expect(user.reload.sidebar_collapsed).to be(true)
    end

    it 'persists a preference even without a CSRF token in the test environment' do
      patch admin_sidebar_path, params: { sidebar_collapsed: 'true' }, as: :json

      expect(response).to have_http_status(:ok)
      expect(user.reload.sidebar_collapsed).to be(true)
    end

    it 'expands the sidebar when the parameter is false' do
      user.update!(sidebar_collapsed: true)

      patch admin_sidebar_path, params: { sidebar_collapsed: 'false' }

      expect(response).to have_http_status(:ok)
      expect(user.reload.sidebar_collapsed).to be(false)
    end

    it 'returns an error when the model rejects a preference update' do
      allow_any_instance_of(User).to receive(:update!).and_raise(
        ActiveRecord::RecordInvalid.new(user)
      )

      patch admin_sidebar_path, params: { sidebar_collapsed: 'true' }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'requires authentication' do
      sign_out user

      patch admin_sidebar_path, params: { sidebar_collapsed: 'true' }

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end

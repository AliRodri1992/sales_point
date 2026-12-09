# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin sidebar navigation icons', type: :request do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :english) }

  before do
    create(:organization_membership, user:, organization:)
    allow(DemoRequests::Access).to receive(:organization).and_return(organization)
    create(:user_role, user:, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in user
  end

  it 'renders distinct SVG icons with accessible labels for each audited navigation entry' do
    get admin_dashboard_path

    expect(response).to have_http_status(:ok)
    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar).to be_present

    names = %w[
      purchases purchase-requests purchase-quotations purchase-orders goods-receipts
      purchase-returns accounts-payable cash-register
      demo-requests suppliers price-lists promotions
    ]
    names.each do |name|
      svg = sidebar.at_css("svg[data-sidebar-icon='#{name}']")
      expect(svg).to be_present, "Missing SVG icon for #{name}"
      expect(svg['aria-hidden']).to eq('true')
      expect(svg['stroke']).to eq('currentColor')
      expect(svg.at_css('path, rect, circle')).to be_present
      expect(svg['class']).to match(/\bsize-[45]\b/)
      expect(svg.parent.at_css('.sidebar-label')).to be_present
    end
  end

  it 'makes future features non-clickable and gives the sidebar a mobile close control' do
    get admin_dashboard_path

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar.at_css('nav a[href="#"]')).to be_nil
    expect(sidebar.css('nav [aria-disabled="true"]')).not_to be_empty
    close_button = sidebar.at_css('#sidebarCloseButton')
    expect(close_button['aria-label']).to eq(
      I18n.t('admin.shared.sidebar.close_navigation', locale: :en)
    )
    expect(close_button.at_css('svg path')).to be_present
    expect(sidebar['aria-labelledby']).to eq('adminSidebarNavigationLabel')
    expect(sidebar['aria-label']).to eq(I18n.t('admin.shared.sidebar.navigation', locale: :en))
    expect(sidebar.at_css('nav')['aria-labelledby']).to eq('adminSidebarNavigationLabel')
    expect(sidebar.at_css('nav')['aria-label']).to be_nil
    expect(sidebar.css('a[aria-label]')).not_to be_empty
    expect(sidebar.css('a[aria-label]')).to all(satisfy { |link| link['aria-label'].present? })
    expect(sidebar.at_css('#adminSidebarNavigationLabel').text).to eq(
      I18n.t('admin.shared.sidebar.navigation', locale: :en)
    )
    expect(sidebar.css('.sidebar-catalog > summary[aria-label]').length).to eq(3)
    expect(sidebar.at_css("a[href='#{admin_suppliers_path}']")['aria-current']).to eq('false')
    expect(sidebar.to_html).not_to include('data-tooltip="Low stock">8')
  end

  it 'lists purchases in workflow order and highlights only the current destination' do
    destinations = [admin_purchase_requests_path, admin_purchase_quotations_path,
                    admin_purchase_orders_path, admin_goods_receipts_path, admin_purchase_returns_path]

    destinations.each do |path|
      get path

      expect(response).to have_http_status(:ok)
      sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
      group = sidebar.at_css('#sidebarPurchases')
      expect(group['data-section-active']).to eq('true')
      expect(group.has_attribute?('open')).to be(true)
      expect(group.css('.sidebar-submenu a').pluck('href')).to eq(destinations)
      content = Nokogiri::HTML(response.body).at_css('#adminDashboardContent')
      expect(content.css('nav:not([aria-label]) a').pluck('href') & destinations).to be_empty
      expect(sidebar.css('nav a[aria-current="page"]').pluck('href')).to eq([path])
    end
  end

  it 'highlights supplier dossier subpages under Suppliers with aria-current' do
    supplier = create(:supplier, organization:)

    get admin_supplier_addresses_path(supplier)

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar.at_css("a[href='#{admin_suppliers_path}']")['aria-current']).to eq('page')
  end

  it 'hides administrative links from users limited to an assigned branch' do
    branch = create(:branch, organization:)
    user.user_roles.destroy_all
    create(:user_role, user:, branch:, system_role: create(:system_role, :branch, code: 'employee'))

    get admin_dashboard_path

    expect(response).to have_http_status(:ok)
    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar.at_css("a[href='#{system_roles_path}']")).to be_nil
    expect(sidebar.at_css("a[href='#{admin_users_path}']")).to be_nil
    expect(sidebar.at_css("a[href='#{admin_branches_path}']")).to be_present
    expect(sidebar.at_css("a[href='#{admin_demo_requests_path}']")).to be_nil
    expect(sidebar.at_css("a[href='#{admin_suppliers_path}']")).to be_nil
    expect(sidebar.at_css('#sidebarPurchases')).to be_nil
  end

  it 'automatically provisions a newly introduced supplier permission to the admin role' do
    permission = create(:permission, code: 'suppliers.schedules.view')
    role = user.system_roles.find_by!(code: 'administrator')

    expect(role.permissions).to include(permission)
    expect(user.permission?('suppliers.schedules.view')).to be(true)
  end

  it 'keeps the catalog link consistent with the category access policy' do
    get admin_dashboard_path

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    visible = sidebar.at_css("a[href='#{admin_categories_path}']").present?
    expect(visible).to eq(CategoryPolicy.new(user, Category).index?)
  end

  it 'retains a single accessible account trigger for the collapsed sidebar' do
    user.update!(sidebar_collapsed: true)
    get admin_dashboard_path

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    trigger = sidebar.at_css('#sidebarUserMenuButton')
    expect(trigger['aria-controls']).to eq('sidebarUserMenu')
    expect(trigger.at_css('.sidebar-avatar-initials')).to be_present
    expect(sidebar.at_css('.sidebar-avatar')).to be_present
    expect(sidebar.at_css('.sidebar-brand-link')).to be_present
  end

  it 'keeps SVG navigation icons when the sidebar is collapsed' do
    user.update!(sidebar_collapsed: true)

    get admin_dashboard_path

    sidebar = Nokogiri::HTML(response.body).at_css('#adminSidebar')
    expect(sidebar['class']).to include('sidebar-collapsed')
    purchase_orders = sidebar.at_css("a[href='#{admin_purchase_orders_path}']")
    accounts_payable = sidebar.at_css("a[href='#{admin_account_payables_path}']")

    expect(purchase_orders.at_css("svg[data-sidebar-icon='purchase-orders']")).to be_present
    expect(accounts_payable.at_css("svg[data-sidebar-icon='accounts-payable']")).to be_present
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin::Products', type: :request do
  include Devise::Test::IntegrationHelpers

  let!(:user) { create(:user, status: 'active') }
  let!(:organization) { create(:organization) }

  before do
    create(:organization_membership, user:, organization:)
    role = create(:system_role, :system)
    create(:user_role, user:, system_role: role)
    GranularPermissionCatalog.sync!
    codes = GranularPermissionCatalog::ACTIONS.map { |action| "products.#{action}" }
    Permission.where(code: codes).find_each do |permission|
      create(:system_role_permission, system_role: role, permission:)
    end
    sign_in user
  end

  after do
    sign_out user
  end

  include SqlQueryRecorder

  describe 'GET /admin/products compact listing' do
    it 'groups identifiers and featured state in Product and keeps five essential columns in every locale' do
      category = create(:category, organization:, name: 'Coffee category')
      create(:product, organization:, category:, name: 'Compact coffee', code: 'COFFEE-01',
                       sku: 'COFFEE-SKU', featured: true)

      %w[es en ko].each do |locale|
        language = Language.find_by(code: locale) || create(:language, code: locale)
        user.update!(language:)
        get admin_products_path(search: 'COFFEE-01')
        document = Nokogiri::HTML(response.body)
        headings = document.css('.products-directory table thead th').map { |cell| cell.text.strip }
        keys = %w[activerecord.models.product admin.products.index.columns.price admin.products.index.columns.stock
                  admin.products.index.columns.status admin.products.index.columns.actions]
        expect(headings).to eq(keys.map { |key| I18n.t(key, locale:, raise: true) })
        identity = document.at_css('.products-directory tbody tr td:first-child')
        expect(identity.text).to include('Compact coffee', 'COFFEE-01', 'COFFEE-SKU')
        expect(identity.at_css('.products-list-featured .sr-only').text).to eq(
          I18n.t('admin.products.index.columns.featured', locale:, raise: true)
        )
        expect(document.css('.products-directory tbody tr td').size).to eq(5)
        expect(document.at_css('.products-directory tbody').text).not_to include(category.name)
      end
    end

    it 'keeps the localized directory help available with or without results' do
      %w[es en ko].each do |locale|
        language = Language.find_by(code: locale) || create(:language, code: locale)
        user.update!(language:)
        get admin_products_path
        expect(response).to have_http_status(:ok)
        heading = Nokogiri::HTML(response.body).at_css('.products-directory .promotion-directory-title')
        trigger = heading.at_css('[aria-controls="products-help-directory"]')
        title = I18n.t('admin.products.index.card_title', locale:)
        expect(trigger['aria-label']).to eq(I18n.t('admin.products.directory_help.label', locale:, title:, raise: true))
        expect(heading.at_css('#products-help-directory .languages-help-mascot')).to be_present
        expect(heading.at_css('#products-help-directory').text).to include(
          I18n.t('admin.products.directory_help.directory.purpose', locale:, raise: true)
        )
      end

      create(:product, organization:, name: 'Directory coffee', code: 'DIR-COFFEE')
      [admin_products_path, admin_products_path(search: 'no matching product 000')].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        document = Nokogiri::HTML(response.body)
        selector = '.products-directory .promotion-directory-title [aria-controls="products-help-directory"]'
        expect(document.at_css(selector)).to be_present
      end
    end

    it 'omits empty SKU and featured decorations from an ordinary product' do
      create(:product, organization:, name: 'Plain coffee', code: 'PLAIN-COFFEE', sku: nil, featured: false)
      get admin_products_path(search: 'PLAIN-COFFEE')
      identity = Nokogiri::HTML(response.body).at_css('.products-directory .products-list-identity')

      expect(identity).to be_present
      expect(identity.text).to include('PLAIN-COFFEE')
      expect(identity.at_css('.products-list-identifier--sku')).to be_nil
      expect(identity.at_css('.products-list-featured')).to be_nil
    end
  end

  describe 'GET /admin/products column sorting' do
    let!(:empty) { create(:product, organization:, name: 'Z zero', status: 'inactive') }
    let!(:small) { create(:product, organization:, name: 'A small', status: 'active') }
    let!(:large) { create(:product, organization:, name: 'M large', status: 'active') }
    let!(:also_empty) { create(:product, organization:, name: 'B zero', status: 'inactive') }

    before do
      branch = create(:branch, organization:)
      second_branch = create(:branch, organization:, name: 'Second stock branch')
      create(:inventory, organization:, branch:, product: small, stock: 2)
      create(:inventory, organization:, branch: second_branch, product: small, stock: 3)
      create(:inventory, organization:, branch:, product: large, stock: 20)
    end

    def product_names
      Nokogiri::HTML(response.body).css('.products-directory tbody .catalog-list-name').map { |node| node.text.strip }
    end

    it 'marks the effective default sort and exposes paired arrows for four data columns' do
      get admin_products_path
      document = Nokogiri::HTML(response.body)
      headers = document.css('.products-directory thead th')

      expect(headers.first['aria-sort']).to eq('ascending')
      expect(headers[1..3].pluck('aria-sort')).to eq(%w[none none none])
      expect(document.css('.products-sort-link').size).to eq(4)
      expect(document.css('.products-sort-link .products-sort-arrows svg').size).to eq(8)
      expect(headers.last.at_css('a')).to be_nil
      query = Rack::Utils.parse_query(URI.parse(headers.first.at_css('a')['href']).query)
      expect(query).to include('sort' => 'products.name', 'direction' => 'desc')
    end

    it 'orders the displayed stock total across branches with zero fallback and stable ties' do
      foreign = create(:organization)
      foreign_product = create(:product, organization: foreign, name: 'Foreign inventory')
      create(:inventory, organization: foreign, branch: create(:branch, organization: foreign),
                         product: foreign_product, stock: 999)

      get admin_products_path(sort: 'products.stock', direction: 'asc')
      expect(product_names).to eq([empty.name, also_empty.name, small.name, large.name])
      get admin_products_path(sort: 'products.stock', direction: 'desc')
      expect(product_names).to eq([large.name, small.name, empty.name, also_empty.name])
      expect(Nokogiri::HTML(response.body).at_css('th[aria-sort="descending"]').text.strip).to eq(
        I18n.t('admin.products.index.columns.stock')
      )
    end

    it 'orders status in both directions without changing the identifier tie breaker' do
      get admin_products_path(sort: 'products.status', direction: 'asc')
      expect(product_names).to eq([small.name, large.name, empty.name, also_empty.name])
      get admin_products_path(sort: 'products.status', direction: 'desc')
      expect(product_names).to eq([empty.name, also_empty.name, small.name, large.name])
    end
  end

  describe 'GET /admin/products' do
    it 'queries inventory stock totals once for a page of products', :n_plus_one do
      statements = recorded_sql_queries { get admin_products_path }

      expect(response).to have_http_status(:ok)
      stock_sums = statements.grep(/SUM\([^\n]*stock[^\n]*\)/i)
      expect(stock_sums.size).to eq(1)
    end

    let!(:product) { create(:product, organization:, name: 'Coca-Cola', code: 'PROD-COLA') }

    before do
      create_list(:product, 15, organization:)
    end

    it 'returns ten products per page with the shared results counter' do
      get admin_products_path(per_page: 10)

      expect(response).to have_http_status(:ok)
      directory = Nokogiri::HTML(response.body).at_css('.products-directory')
      expect(directory.css('tbody tr').size).to eq(10)
      total = organization.products.not_deleted.count
      expect(directory.text).to include(I18n.t('admin.catalog_directory.showing_total', shown: 10, total:))
    end

    it 'shows the total count of products (not just page count)' do
      get admin_products_path(per_page: 5, page: 2)

      expect(response).to have_http_status(:ok)
      directory = Nokogiri::HTML(response.body).at_css('.products-directory')
      total = organization.products.not_deleted.count
      expect(directory.css('tbody tr').size).to eq(5)
      expect(directory.at_css('.promotion-directory-count').text.strip).to eq(total.to_s)
      expect(directory.text).to include(I18n.t('admin.catalog_directory.showing_total', shown: 5, total:))
    end

    it 'respects the per_page query param' do
      get admin_products_path(per_page: 5)

      expect(response).to have_http_status(:ok)
    end

    it 'filters by search query on name, code, sku or barcode' do
      get admin_products_path(search: 'Coca-Cola')

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Coca-Cola')
    end

    it 'filters by status' do
      get admin_products_path(status: 'active')

      expect(response).to have_http_status(:ok)
    end

    it 'sorts by name in descending order when direction=desc' do
      get admin_products_path(sort: 'products.name', direction: 'desc')

      expect(response).to have_http_status(:ok)
    end

    it 'sorts by code column' do
      get admin_products_path(sort: 'products.code')

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /admin/products/:id' do
    it 'finds a product by numeric database id' do
      product = create(:product, organization:, name: 'Product By Id')

      get admin_product_path(product.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Product By Id')
    end

    it 'finds a product by slug' do
      product = create(:product, organization:, name: 'Product By Slug', slug: 'product-by-slug')

      get admin_product_path(product.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Product By Slug')
    end

    it 'refuses ambiguous legacy product routes rather than opening the wrong record' do
      create(:product, organization:, code: 'COFFEE', slug: 'first-product')
      legacy = create(:product, organization:, code: 'SECOND-CODE', slug: 'second-product')
      # Legacy collision prior to validation rollout.
      # rubocop:disable-next Rails/SkipsModelValidations
      legacy.update_columns(slug: 'coffee')
      get admin_product_path('coffee')

      expect(response).to redirect_to(admin_products_path)
      expect(flash[:alert]).to eq(I18n.t('admin.products.index.not_found'))
    end

    it 'finds a product by code when the slug does not match' do
      product = create(:product, organization:, name: 'Product By Code', code: 'LOOKUP-CODE')

      get admin_product_path(product.code)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Product By Code')
    end

    it 'redirects to the catalog with an alert for an unknown product' do
      get admin_product_path('missing-product')

      expect(response).to redirect_to(admin_products_path)
      expect(flash[:alert]).to eq(I18n.t('admin.products.index.not_found'))
    end
  end

  describe 'GET /admin/products/new' do
    it 'renders the new product form with default values' do
      get new_admin_product_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('name="product[name]"')

      document = Nokogiri::HTML(response.body)
      form = document.at_css('form[action="/admin/products"]')
      expect(form['novalidate']).to be_present
      %w[product_name product_code product_price].each do |field|
        expect(document.at_css("label[for='#{field}'] .text-rose-600")).to be_present
        expect(document.at_css("##{field}")['required']).to be_nil
      end
    end
  end

  describe 'POST /admin/products' do
    it 'sends a "created" notification to the current user' do
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: 'PROD-NEW', name: 'New Product', price: 10 } }
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('created')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to)
        .with("products_catalog_#{organization.id}")

      post admin_products_path(format: :turbo_stream),
           params: { product: { code: 'PROD-NEW', name: 'New Product', price: 10 } }
    end

    it 'refreshes viewers so each receives actions authorized for their own account' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to)
        .with("products_catalog_#{organization.id}")

      post admin_products_path,
           params: { product: { code: 'PROD-BROADCAST', name: 'Broadcast Product', price: 10 } }

      expect(response).to redirect_to(admin_products_path)
    end

    it 'renders the form when a unique index rejects the create' do
      allow_any_instance_of(Product).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)

      post admin_products_path,
           params: { product: { code: 'PROD-DUPLICATE', name: 'Duplicate Product', price: 10 } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'defaults the status to active when not provided' do
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: 'PROD-NEW', name: 'New Product', price: 10 } }
      end.to change(Product, :count).by(1)

      expect(Product.find_by(code: 'PROD-NEW').status).to eq('active')
    end

    it 'does not persist the product when name is blank' do
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: 'PROD-NEW', name: '', price: 10 } }
      end.not_to change(Product, :count)
    end

    it 'does not persist the product when code is blank' do
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: '', name: 'New Product', price: 10 } }
      end.not_to change(Product, :count)
    end

    it 'does not persist the product when code is already taken' do
      create(:product, organization:, code: 'duplicate')
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: 'duplicate', name: 'New Product', price: 10 } }
      end.not_to change(Product, :count)
    end

    it 'does not persist the product when price is negative' do
      expect do
        post admin_products_path(format: :turbo_stream),
             params: { product: { code: 'PROD-NEG', name: 'Negative Price', price: -5 } }
      end.not_to change(Product, :count)
    end

    it 'renders the create status with validation errors on invalid data' do
      post admin_products_path(format: :turbo_stream),
           params: { product: { code: '', name: '', price: 10 } }

      expect(response).to have_http_status(:unprocessable_content)

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('.catalog-error')).to be_nil
      expect(document.text).not_to include(I18n.t('admin.catalog_design.fix_errors'))
      %w[product_name_error product_code_error].each do |id|
        expect(document.at_css("##{id}")).to be_present
      end
      expect(document.at_css('#product_name_error').text.strip).to be_present
      expect(document.at_css('#product_code_error').text.strip).to be_present
    end
  end

  describe 'PATCH /admin/products/:id' do
    let!(:product) { create(:product, organization:, name: 'Old Name', code: 'old_code', price: 10) }

    it 'sends an "updated" notification to the current user' do
      expect do
        patch admin_product_path(product, format: :turbo_stream),
              params: { product: { name: 'New Name', code: 'old_code', price: 10 } }
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('updated')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to)
        .with("products_catalog_#{organization.id}")

      patch admin_product_path(product, format: :turbo_stream),
            params: { product: { name: 'New Name', code: 'old_code' } }
    end

    it 'updates the product name' do
      patch admin_product_path(product, format: :turbo_stream),
            params: { product: { name: 'New Name', code: 'old_code' } }

      expect(product.reload.name).to eq('New Name')
    end

    it 'does not update the product when name is blank' do
      patch admin_product_path(product, format: :turbo_stream),
            params: { product: { name: '', code: 'old_code' } }

      expect(product.reload.name).to eq('Old Name')
    end

    it 'renders the edit form when a unique index rejects the update' do
      allow_any_instance_of(Product).to receive(:save).and_raise(ActiveRecord::RecordNotUnique)

      patch admin_product_path(product),
            params: { product: { name: 'Conflicting Name', code: 'old_code' } }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'DELETE /admin/products/:id' do
    let!(:product) { create(:product, organization:, name: 'ToDelete', code: 'del_prod', price: 10) }

    it 'sends a "destroyed" notification to the current user' do
      expect do
        delete admin_product_path(product, format: :turbo_stream)
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('destroyed')
    end

    it 'stores the actor user in the notification params' do
      delete admin_product_path(product, format: :turbo_stream)

      notification = Noticed::Notification.last
      expect(notification.params[:user]).to eq(user)
    end

    it 'keeps the soft-deleted product record accessible on the notification' do
      delete admin_product_path(product, format: :turbo_stream)

      notification = Noticed::Notification.last
      expect(notification.record).to be_a(Product)
      expect(notification.record.code).to eq('del_prod')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_refresh_to)
        .with("products_catalog_#{organization.id}")

      delete admin_product_path(product, format: :turbo_stream)
    end

    it 'soft-deletes the product' do
      expect do
        delete admin_product_path(product, format: :turbo_stream)
      end.to change { Product.not_deleted.count }.by(-1)
      expect(Product.with_deleted.find(product.id).deleted_at).not_to be_nil
    end

    it 'redirects safely when the delete operation raises RecordNotFound' do
      allow_any_instance_of(Product).to receive(:update!).and_raise(ActiveRecord::RecordNotFound)

      delete admin_product_path(product)

      expect(response).to redirect_to(admin_products_path)
    end

    it 'redirects with an alert when the delete operation raises another error' do
      allow_any_instance_of(Product).to receive(:update!).and_raise(StandardError, 'delete failed')

      delete admin_product_path(product)

      expect(response).to redirect_to(admin_products_path)
      expect(flash[:alert]).to eq(I18n.t('admin.products.destroy_failed'))
    end

    it 'appears in user.notifications even when the product is soft-deleted' do
      delete admin_product_path(product, format: :turbo_stream)

      notification = user.notifications.find_by(
        noticed_events: { record_type: 'Product', record_id: product.id }
      )
      expect(notification).to be_present
      expect(notification.params[:action]).to eq('destroyed')
    end
  end

  describe 'advanced product filters' do
    it 'renders an expandable filter panel with a compact search action' do
      create(:product, organization:)
      get admin_products_path
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('details.products-filters__advanced')).to be_present
      button = document.at_css('button.products-v9-filter-submit')
      expect(button).to be_present
      expect(button['class']).to include('products-v9-filter-submit')
    end

    it 'combines category, tracking, featured and price filters within this organization' do
      category = create(:category, organization:)
      attrs = { category:, tracking_mode: :lot, featured: true, price: 80 }
      chosen = create(:product, organization:, **attrs, name: 'Matching catalog item')
      unmatched = { organization:, category:, tracking_mode: :none, featured: false, price: 140 }
      create(:product, **unmatched, name: 'Not matching item')
      foreign_organization = create(:organization)
      foreign_category = create(:category, organization: foreign_organization)
      foreign_attrs = { organization: foreign_organization, category: foreign_category, tracking_mode: :lot }
      create(:product, **foreign_attrs, featured: true, price: 80, name: 'Foreign catalog item')

      filters = {
        category_id: category.id, tracking_mode: 'lot', featured: 'true',
        min_price: '60', max_price: '90'
      }
      get admin_products_path, params: filters

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(chosen.name)
      expect(response.body).not_to include('Not matching item', 'Foreign catalog item')
      expect(Nokogiri::HTML(response.body).at_css('details.products-filters__advanced').key?('open')).to be(true)
    end

    it 'shows only this organization categories in the advanced filters' do
      visible = create(:category, organization:)
      create(:product, organization:, category: visible)
      foreign = create(:category, organization: create(:organization))
      get admin_products_path

      expect(response.body).to include(visible.name)
      expect(response.body).not_to include(foreign.name)
    end

    it 'keeps the filter form, sorting and pagination on full-page navigations' do
      create_list(:product, 12, organization:, featured: true)

      get admin_products_path, params: { featured: 'true' }

      document = Nokogiri::HTML(response.body)
      form = document.at_css('form.products-filters')
      expect(form['data-turbo-frame']).to eq('_top')
      expect(form['data-controller']).to include('products-search')
      expect(document.at_css('#products_search')['data-action']).to include('debouncedSubmit')
      expect(document.css('#admin_products_list th a[data-turbo-frame="_top"]')).to be_present
      expect(document.css('#admin_products_list a[data-turbo-frame="_top"]')).to be_present
    end

    it 'renders removable, accessible chips and restores advanced selections from the query' do
      category = create(:category, organization:)
      create(:product, organization:, category:, featured: false, tracking_mode: :none)
      get admin_products_path, params: { status: 'active', category_id: category.id,
                                         featured: 'false', tracking_mode: 'none' }

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('details.products-filters__advanced').key?('open')).to be(true)
      chips = document.css('nav.products-filter-chips a.products-filter-chip')
      expect(chips.size).to eq(4)
      expect(chips.map(&:text).join).to include(category.name)
      expect(chips.pluck('aria-label')).to all(be_present)

      category_chip = chips.find { |chip| chip.text.include?(category.name) }
      query = Rack::Utils.parse_query(URI.parse(category_chip['href']).query)
      expect(query).not_to have_key('category_id')
      expect(query['featured']).to eq('false')
      expect(query['status']).to eq('active')
    end

    it 'lays out six advanced filters in the same sequence as the Products template' do
      create(:product, organization:)
      get admin_products_path

      document = Nokogiri::HTML(response.body)
      grid = document.at_css('form.products-filters .products-v9-filter-grid')
      expect(grid.at_css('button.products-v9-filter-submit')).to be_present
      fields = document.css('.products-template-advanced-grid > .products-filters__field')
      expect(fields.size).to eq(6)
      expect(fields.map { |field| field.css('select, input').size }).to eq([1, 1, 1, 1, 1, 1])
      expect(fields.map { |field| field.at_css('label').text }).to all(be_present)
      expect(fields[4].at_css('label').text).to include('MXN')
      expect(fields[5].at_css('label').text).to include('MXN')
    end

    it 'offers branded, searchable category choices and keeps Search compact' do
      create(:product, organization:)
      get admin_products_path

      document = Nokogiri::HTML(response.body)
      category = document.at_css('#products_category')
      expect(category.parent['data-controller']).to include('delta-select')
      expect(category.parent['data-searchable']).to eq('true')
      button = document.at_css('button.products-v9-filter-submit')
      expect(button['class']).to include('products-v9-filter-submit')
      expect(button['type']).to eq('submit')
    end

    it 'offers to clear filters when no products match' do
      create(:product, organization:, name: 'An unrelated product')

      get admin_products_path, params: { search: 'THIS-DOES-NOT-EXIST' }

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('#admin_products_list').text).to include(
        I18n.t('admin.catalog_directory.no_matches_title')
      )
      expect(document.at_css('#admin_products_list a[href="/admin/products"]')).to be_present
    end

    it 'preserves the selected sorting and page size in the advanced filters form' do
      create(:product, organization:)
      get admin_products_path, params: { sort: 'products.price', direction: 'desc',
                                         per_page: '5', status: 'active' }

      document = Nokogiri::HTML(response.body)
      form = document.at_css('form.products-filters')
      expect(form.at_css('input[name="sort"]')['value']).to eq('products.price')
      expect(form.at_css('input[name="direction"]')['value']).to eq('desc')
      expect(form.at_css('input[name="per_page"]')['value']).to eq('5')
      expect(form.at_css('button.products-v9-filter-submit')['name']).to be_nil
    end

    it 'does not propagate invalid sorting values through the filters form' do
      create(:product, organization:)
      get admin_products_path, params: { sort: 'products.dangerous', direction: 'wrong', per_page: '9999' }

      form = Nokogiri::HTML(response.body).at_css('form.products-filters')
      expect(form.at_css('input[name="sort"]')).to be_nil
      expect(form.at_css('input[name="direction"]')).to be_nil
      expect(form.at_css('input[name="per_page"]')).to be_nil
    end

    it 'uses the configured currency unit instead of a mismatched locale symbol' do
      create(:product, organization:, name: 'Currency fixture product', price: 150)
      get admin_products_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('MXN')
      expect(response.body).not_to include('€ MXN')
    end

    it 'filters available, depleted and low-stock products using tenant inventories' do
      branch = create(:branch, organization:)
      available = create(:product, organization:, name: 'Low quantity item')
      depleted = create(:product, organization:, name: 'Depleted item')
      create(:inventory, organization:, branch:, product: available, stock: 2, min_stock: 5)
      create(:inventory, organization:, branch:, product: depleted, stock: 0, min_stock: 5)

      get admin_products_path(stock_status: 'low')
      expect(response.body).to include(available.name, depleted.name)
      get admin_products_path(stock_status: 'available')
      expect(response.body).to include(available.name)
      expect(response.body).not_to include(depleted.name)
      get admin_products_path(stock_status: 'out')
      expect(response.body).to include(depleted.name)
      expect(response.body).not_to include(available.name)
    end

    it 'shows a localized error and retains results when the price range is inverted' do
      item = create(:product, organization:, name: 'Product within visible list', price: 60)
      get admin_products_path(min_price: '200', max_price: '100')

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('#admin_products_list').text).to include(item.name)
      expect(document.at_css('#products_price_range_error').text).to eq(
        I18n.t('admin.catalog_design.product_price_range_invalid')
      )
      expect(document.at_css('#products_min_price')['aria-invalid']).to eq('true')
      expect(document.at_css('#products_max_price')['aria-describedby']).to eq('products_price_range_error')
    end

    it 'ignores invalid negative or nonnumeric price filters' do
      item = create(:product, organization:, price: 60, name: 'Visible price filter')
      get admin_products_path(min_price: '-1', max_price: 'not-a-number')
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(item.name)
    end
  end

  describe 'GET /admin/products filter and pagination edge cases' do
    it 'filters to featured products' do
      featured = create(:product, organization:, name: 'Featured Item', featured: true)
      create(:product, organization:, name: 'Regular Item', featured: false)

      get admin_products_path, params: { featured: 'true' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(featured.name)
      expect(response.body).not_to include('Regular Item')
    end

    it 'filters out featured products when featured=false' do
      create(:product, organization:, name: 'Featured Item', featured: true)
      regular = create(:product, organization:, name: 'Regular Item', featured: false)

      get admin_products_path, params: { featured: 'false' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(regular.name)
      expect(response.body).not_to include('Featured Item')
    end

    it 'does not filter status when status=all' do
      create(:product, organization:, name: 'Active Item', status: :active)
      create(:product, organization:, name: 'Inactive Item', status: :inactive)

      get admin_products_path, params: { status: 'all' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Active Item')
      expect(response.body).to include('Inactive Item')
    end

    it 'falls back to the default sort column and direction for invalid values' do
      create(:product, organization:, name: 'Alpha Item')
      create(:product, organization:, name: 'Zulu Item')

      get admin_products_path, params: { sort: 'products.unsafe_column', direction: 'sideways' }

      expect(response).to have_http_status(:ok)
      expect(response.body.index('Alpha Item')).to be < response.body.index('Zulu Item')
    end

    it 'normalizes a page below one to the first page' do
      create_list(:product, 12, organization:)

      get admin_products_path, params: { page: 0 }

      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).css('tbody tr').size).to eq(10)
    end

    it 'clamps a page beyond the last page to the last page' do
      create_list(:product, 12, organization:)

      get admin_products_path, params: { page: 999 }

      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).css('tbody tr').size).to eq(2)
    end

    it 'uses the default page size for an unsupported per_page value' do
      create_list(:product, 12, organization:)

      get admin_products_path, params: { per_page: 7 }

      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).css('tbody tr').size).to eq(10)
    end

    it 'searches by SKU and barcode' do
      sku_product = create(:product, organization:, name: 'SKU Match', sku: 'SKU-COVERAGE-01')
      barcode_product = create(:product, organization:, name: 'Barcode Match', barcode: 'BAR-COVERAGE-01')
      create(:product, organization:, name: 'No Match')

      get admin_products_path, params: { search: 'SKU-COVERAGE-01' }
      expect(response.body).to include(sku_product.name)
      expect(response.body).not_to include('No Match')

      get admin_products_path, params: { search: 'BAR-COVERAGE-01' }
      expect(response.body).to include(barcode_product.name)
      expect(response.body).not_to include('No Match')
    end
  end
  describe 'product catalog integrity regressions' do
    it 'soft-retires an existing secondary barcode through the product editor' do
      product = create(:product, organization:)
      barcode = product.product_barcodes.create!(value: 'SECONDARY-BAR-01', symbology: 'code128')

      patch admin_product_path(product),
            params: { product: { product_barcodes_attributes: [{ id: barcode.id, _destroy: '1' }] } }

      expect(response).to redirect_to(admin_products_path)
      expect(ProductBarcode.with_deleted.find(barcode.id).deleted_at).to be_present
    end

    it 'refuses to retire the canonical primary barcode by forging nested attributes' do
      product = create(:product, organization:, barcode: 'PRIMARY-BAR-01')
      product.update!(barcode: 'PRIMARY-BAR-02')
      primary = product.product_barcodes.find_by!(primary: true)

      patch admin_product_path(product),
            params: { product: { product_barcodes_attributes: [{ id: primary.id, _destroy: '1' }] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(ProductBarcode.find(primary.id)).to be_present
      expect(product.reload.barcode).to eq('PRIMARY-BAR-02')
    end

    it 'reports main barcode format failures directly below the barcode field' do
      post admin_products_path,
           params: { product: { name: 'Bad barcode', code: 'BAD-BAR-01', price: 20,
                                barcode: "bad\nbarcode" } }

      expect(response).to have_http_status(:unprocessable_content)
      document = Nokogiri::HTML(response.body)
      field = document.at_css('#product_barcode')
      expect(field['aria-invalid']).to eq('true')
      expect(document.at_css("##{field['aria-describedby']}")).to be_present
    end

    it 'saves a new variant, presentation and their barcode association in a single request' do
      attributes = {
        name: 'Single transaction bundle', code: 'BUNDLE-CATALOG', price: 50,
        product_variants_attributes: {
          '0' => { name: 'Large', sku: 'BUNDLE-LARGE', client_key: 'variant-a' }
        },
        product_presentations_attributes: {
          '0' => { name: 'Box', units: 6, client_key: 'presentation-a' }
        },
        product_barcodes_attributes: {
          '0' => { value: 'BUNDLE-LARGE-BOX', symbology: 'code128',
                   product_variant_id: 'new:variant-a', product_presentation_id: 'new:presentation-a' }
        }
      }
      post admin_products_path, params: { product: attributes }

      expect(response).to have_http_status(:redirect)
      created = Product.find_by!(code: 'BUNDLE-CATALOG')
      barcode = created.product_barcodes.find_by!(value: 'BUNDLE-LARGE-BOX')
      expect(barcode.product_variant.name).to eq('Large')
      expect(barcode.product_presentation.name).to eq('Box')
      expect(barcode.product_variant.product).to eq(created)
      expect(barcode.product_presentation.product).to eq(created)
    end

    it 'rejects a forged temporary reference and does not persist the product' do
      expect do
        post admin_products_path,
             params: { product: { name: 'Invalid option', code: 'BAD-PENDING-OPTION', price: 20,
                                  product_barcodes_attributes: {
                                    '0' => { value: 'BAD-PENDING', symbology: 'code128',
                                             product_variant_id: 'new:unrecognized-option' }
                                  } } }
      end.not_to change(Product, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'gives each invalid nested variant a distinct, associated error element' do
      post admin_products_path,
           params: { product: { name: 'Nested errors', code: 'BAD-NEST-01', price: 20,
                                product_variants_attributes: {
                                  '0' => { name: '', sku: 'BAD-VARIANT-A' },
                                  '1' => { name: '', sku: 'BAD-VARIANT-B' }
                                } } }

      expect(response).to have_http_status(:unprocessable_content)
      document = Nokogiri::HTML(response.body)
      fields = document.css('#product-variants [data-nested-catalog-rows] input[name$="[name]"]')
      expect(fields.size).to eq(2)
      ids = fields.map { |field| field.attributes.fetch('aria-describedby').value }
      expect(ids).to all(be_present)
      expect(ids.uniq.size).to eq(2)
      ids.each { |id| expect(document.at_css("##{id}")).to be_present }
    end

    it 'displays historical prices with the event currency rather than the page locale currency' do
      product = create(:product, organization:, price: 85)
      get admin_product_path(product)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('MXN')
      expect(response.body).not_to include('€ MXN')
    end

    it 'explains a segment-mismatched price list in the quote response' do
      product = create(:product, organization:)
      role = user.system_roles.sole
      %w[price_lists.access price_lists.show].each do |code|
        create(:system_role_permission, system_role: role, permission: Permission.find_by!(code:))
      end
      attributes = { name: 'Wholesale', code: 'WHS-QUO', currency: 'MXN',
                     status: 'active', customer_segment: 'wholesale' }
      create(:currency, code: 'MXN')
      price_list = organization.price_lists.create!(attributes)
      query = { price_list_id: price_list.id, customer_segment: 'retail' }
      get quote_admin_product_path(product), params: query

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.fetch('error')).to be_present
    end
  end
  describe 'directory sorting like Promociones' do
    it 'omits sorting controls when the search has no results' do
      get admin_products_path(search: 'unmatched')

      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).at_css('form.products-directory-sort')).to be_nil
    end

    it 'renders a searchable Delta dropdown and direction control that preserve filters' do
      create(:product, organization:, name: 'Foo sample', status: 'active')
      get admin_products_path(search: 'foo', status: 'active', per_page: 5,
                              sort: 'products.price', direction: 'desc', page: 2)

      document = Nokogiri::HTML(response.body)
      form = document.at_css('form.products-directory-sort')
      expect(form).to be_present
      expect(form['data-controller']).to include('promotion-directory')
      expect(form.at_css('select#product_sort').parent['data-controller']).to eq('delta-select')
      selected = form.at_css('select#product_sort option[selected]')
      expect(selected['value']).to eq('products.price')
      expect(form.at_css('input[name="search"]')['value']).to eq('foo')
      expect(form.at_css('input[name="status"]')['value']).to eq('active')
      expect(form.at_css('input[name="per_page"]')['value']).to eq('5')
      expect(form.at_css('input[name="direction"]')['value']).to eq('desc')
      expect(form.at_css('input[name="page"]')).to be_nil

      direction = form.at_css('a.promotion-sort-direction')
      expect(direction).to be_present
      query = Rack::Utils.parse_query(URI.parse(direction['href']).query)
      expect(query).to include('sort' => 'products.price', 'direction' => 'asc',
                               'search' => 'foo', 'status' => 'active', 'per_page' => '5')
      expect(query).not_to have_key('page')
    end
  end
end

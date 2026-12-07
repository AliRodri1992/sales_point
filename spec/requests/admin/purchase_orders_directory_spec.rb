# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Purchase orders directory', type: :request do
  let(:organization) { create(:organization) }
  let(:branch) { create(:branch, organization:) }
  let(:supplier) { create(:supplier, organization:) }
  let(:actor) { create(:user, :english) }

  before do
    create(:organization_membership, organization:, user: actor)
    create(:user_role, user: actor, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in actor
  end

  def create_order(code:, status: :draft)
    PurchaseOrder.create!(organization:, branch:, supplier:, currency: supplier.currency,
                          requested_by: actor, code:, status:)
  end

  it 'hides filters, ordering and pagination in an empty catalogue' do
    get admin_purchase_orders_path
    document = Nokogiri::HTML(response.body)

    expect(response).to have_http_status(:ok)
    empty_state = document.at_css('.catalog-list-empty-state[data-directory-state="initial_empty"]')
    expect(empty_state).to be_present
    expect(empty_state.at_css('.catalog-list-empty-icon svg')).to be_present
    expect(empty_state.parent['class'].split).to include('rounded-xl', 'border-slate-200', 'shadow-sm')
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase-order-help-directory')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_nil
    expect(document.at_css('#purchase_order_sort')).to be_nil
    expect(document.at_css('#purchase_orders_per_page')).to be_nil
  end

  it 'keeps recovery filters when a search has no matches' do
    create_order(code: 'PO-ALPHA')
    get admin_purchase_orders_path, params: { search: '%' }
    document = Nokogiri::HTML(response.body)

    expect(response).to have_http_status(:ok)
    empty_state = document.at_css('.catalog-list-empty-state[data-directory-state="no_matches"]')
    expect(empty_state).to be_present
    expect(empty_state.at_css('.catalog-list-empty-icon svg')).to be_present
    expect(empty_state.parent['class'].split).to include('rounded-xl', 'border-slate-200', 'shadow-sm')
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase-order-help-directory')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_present
    expect(document.at_css('#purchase_order_sort')).to be_nil
    expect(document.at_css('#purchase_orders_per_page')).to be_nil
  end

  it 'combines reference filters and literal search with ordering' do
    create_order(code: 'PO-ZULU', status: :approved)
    create_order(code: 'PO-ALPHA', status: :approved)
    create_order(code: 'PO-DRAFT')
    get admin_purchase_orders_path, params: {
      search: 'PO-', status: 'approved', supplier_id: supplier.id, branch_id: branch.id,
      currency_id: supplier.currency.id, sort: 'code', direction: 'asc'
    }
    document = Nokogiri::HTML(response.body)

    expect(response).to have_http_status(:ok)
    expect(document.css('tbody tr td:first-child a').map(&:text)).to eq(%w[PO-ALPHA PO-ZULU])
    expect(document.at_css('#purchase_orders_per_page')).to be_present
    expect(document.at_css('[data-purchase-results]')).to be_present
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase-order-help-directory')).to be_present
    expect(document.at_css('#purchase-order-help-directory .languages-help-mascot')).to be_present
    expect(document.css('.promotion-pagination-arrow').size).to eq(2)
    expect(document.at_css('#purchase-order-help-filters .languages-help-mascot')).to be_present
    expect(document.at_css('#purchase-order-filters').text)
      .to eq(I18n.t('admin.catalog_directory.search_filters_title', locale: :en))
    expect(document.at_css('summary.delta-advanced-filter-trigger .products-filters__advanced-symbol')).to be_present
    expect(document.at_css('summary .products-filters__advanced-count').text).to eq('3')
  end

  it 'offers active currencies even without orders and preserves historical currencies' do
    order = create_order(code: 'PO-HISTORY')
    order.currency.update!(active: false)
    unused = create(:currency, symbol: '€')
    excluded = create(:currency, active: false)

    get admin_purchase_orders_path, params: { currency_id: unused.id }
    document = Nokogiri::HTML(response.body)
    options = document.css('#order_filter_currency_id option').index_by { |option| option['value'] }

    expect(options.fetch(unused.id.to_s)['data-currency-count']).to eq('0')
    expect(options.fetch(unused.id.to_s)['data-currency-symbol']).to eq('€')
    expect(options.fetch(order.currency_id.to_s)['data-currency-count']).to eq('1')
    expect(options).not_to have_key(excluded.id.to_s)
    expect(document.at_css('[data-directory-state="no_matches"]')).to be_present
  end

  it 'can read an order whose currency has been archived' do
    currency = create(:currency)
    order = create_order(code: 'PO-ARCHIVED-CURRENCY')
    order.update!(currency:)
    currency.destroy!

    get admin_purchase_orders_path, params: { currency_id: currency.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(order.code, currency.code)

    get admin_purchase_order_path(order)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(currency.code)
  end

  it 'renders shared contextual help and dynamic line templates in the editor' do
    get new_admin_purchase_order_path
    document = Nokogiri::HTML(response.body)

    expect(response).to have_http_status(:ok)
    expect(document.at_css('[data-nested-catalog-rows]')).to be_present
    expect(document.at_css('template [data-nested-catalog-row]')).to be_present
    expect(document.at_css('#purchase-order-help-items .languages-help-mascot')).to be_present
    expect(document.at_css('#purchase_order_branch_id[aria-required="true"]')).to be_present
  end

  it 'keeps the order detail available without approval decisions or lines' do
    order = create_order(code: 'PO-DETAIL')
    get admin_purchase_order_path(order)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(order.code, 'purchase-order-help-receiving', 'purchase-order-help-history')
  end
end

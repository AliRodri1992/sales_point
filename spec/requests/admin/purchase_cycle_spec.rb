# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Purchasing document and receiving lifecycle', type: :request do
  let(:organization) { create(:organization) }
  let(:branch) { create(:branch, organization:) }
  let(:supplier) { create(:supplier, organization:) }
  let(:product) { create(:product, organization:) }
  let(:user) { create(:user) }

  before do
    create(:organization_membership, user:, organization:)
    create(:user_role, user:, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in user
  end

  def order_attributes
    {
      branch_id: branch.id, supplier_id: supplier.id, currency_id: supplier.currency.id,
      purchase_order_items_attributes: {
        '0' => { product_id: product.id, quantity: 4, units_per_package: 1, unit_price: 12,
                 nonrecoverable_tax: 0, discount_percent: 0 }
      }
    }
  end

  def submitted_order
    PurchaseOrder.create!(
      organization:, branch:, supplier:, currency: supplier.currency, requested_by: user,
      status: :ordered
    ).tap do |order|
      order.purchase_order_items.create!(
        product:, quantity: 4, units_per_package: 1, unit_price: 12
      )
    end
  end

  it 'prefills a quotation from an approved request' do
    request_record = PurchaseRequest.create!(organization:, branch:, requested_by: user, status: :approved)
    request_record.purchase_request_items.create!(product:, quantity: 9)

    get new_admin_purchase_quotation_path(purchase_request_id: request_record.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(request_record.code)
    expect(response.body).to include('9')
  end

  it 'persists quotation lines submitted by the form' do
    post admin_purchase_quotations_path, params: {
      purchase_quotation: {
        supplier_id: supplier.id, currency_id: supplier.currency.id,
        purchase_quotation_items_attributes: {
          '0' => { product_id: product.id, quantity: 3,
                   units_per_package: 1, unit_price: 10, lead_time_days: 2 }
        }
      }
    }

    quotation = organization.purchase_quotations.order(:id).last
    expect(response).to redirect_to(admin_purchase_quotation_path(quotation))
    expect(quotation.purchase_quotation_items.first).to have_attributes(
      product_id: product.id, quantity: 3, unit_price: 10
    )
  end

  it 'persists and snapshots purchase order lines' do
    post admin_purchase_orders_path, params: { purchase_order: order_attributes }

    order = organization.purchase_orders.order(:id).last
    expect(response).to redirect_to(admin_purchase_order_path(order))
    expect(order.purchase_order_items.first).to have_attributes(
      product_id: product.id, quantity: 4, unit_price: 12
    )
    expect(order.total).to eq(48)
  end

  it 'prefills a draft order from an approved quotation while keeping its negotiated prices' do
    quotation = PurchaseQuotation.create!(
      organization:, supplier:, currency: supplier.currency, status: :accepted, valid_until: Date.tomorrow
    )
    quotation.purchase_quotation_items.create!(
      product:, quantity: 6, units_per_package: 3, unit_price: 42, discount_percent: 8
    )

    get new_admin_purchase_order_path(quotation_id: quotation.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('42')
    expect(response.body).to include(quotation.code)
  end

  it 'rejects purchase orders referencing a draft quotation' do
    quotation = PurchaseQuotation.create!(organization:, supplier:, currency: supplier.currency)
    post admin_purchase_orders_path, params: {
      purchase_order: order_attributes.merge(purchase_quotation_id: quotation.id)
    }

    expect(response).to have_http_status(:unprocessable_content)
    expect(organization.purchase_orders.count).to eq(0)
  end

  it 'rejects products from another organization in the purchase order' do
    foreign = create(:product, organization: create(:organization))
    attributes = order_attributes
    attributes[:purchase_order_items_attributes]['0'][:product_id] = foreign.id

    post admin_purchase_orders_path, params: { purchase_order: attributes }

    expect(response).to have_http_status(:unprocessable_content)
    expect(organization.purchase_orders.count).to eq(0)
  end

  it 'receives an order through the controller and updates its branch inventory' do
    order = submitted_order
    post admin_purchase_order_goods_receipts_path(order), params: {
      idempotency_key: 'request-receipt-1',
      entries: { '0' => {
        purchase_order_item_id: order.purchase_order_items.first.id,
        delivered_quantity: 2, accepted_quantity: 2, damaged_quantity: 0
      } }
    }

    receipt = order.goods_receipts.last
    expect(response).to redirect_to(admin_goods_receipt_path(receipt))
    expect(order.reload).to be_partially_received
    expect(Inventory.find_by!(branch:, product:).stock).to eq(2)
  end

  it 'allows skipping an unreceived order line without rejecting the partial delivery' do
    order = submitted_order
    second_product = create(:product, organization:)
    second_line = order.purchase_order_items.create!(
      product: second_product, quantity: 3, units_per_package: 1, unit_price: 5
    )
    post admin_purchase_order_goods_receipts_path(order), params: {
      idempotency_key: 'partial-skip-1',
      entries: {
        '0' => { purchase_order_item_id: order.purchase_order_items.first.id,
                 delivered_quantity: 2, accepted_quantity: 2, damaged_quantity: 0 },
        '1' => { purchase_order_item_id: second_line.id,
                 delivered_quantity: 0, accepted_quantity: 0, damaged_quantity: 0 }
      }
    }

    expect(response).to redirect_to(admin_goods_receipt_path(order.goods_receipts.last))
    expect(order.goods_receipts.last.goods_receipt_items.count).to eq(1)
    expect(Inventory.where(product: second_product).count).to eq(0)
  end

  it 'shows receipt lots only for inventories of the current organization' do
    order = submitted_order
    receipt = Purchases::Receive.call(
      order:, user:, idempotency_key: 'lot-view-1',
      entries: [{ purchase_order_item_id: order.purchase_order_items.first.id,
                  delivered_quantity: 1, accepted_quantity: 1, damaged_quantity: 0 }]
    )
    inventory = receipt.goods_receipt_items.first.inventory_lots.first.inventory
    get admin_branch_inventory_inventory_lots_path(branch, inventory)
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#inventory_lots_sort')).to be_present
    expect(document.at_css('#inventory_lots_per_page')).to be_present

    get admin_branch_inventory_inventory_lots_path(branch, inventory), params: { search: 'missing-lot' }
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('[data-directory-state="no_matches"]')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_present
    expect(document.at_css('#inventory_lots_sort')).to be_nil

    foreign_branch = create(:branch, organization: create(:organization))
    get admin_branch_inventory_inventory_lots_path(foreign_branch, inventory)
    expect(response).to have_http_status(:not_found)
  end

  it 'persists return lines and processes the supplier return' do
    order = submitted_order
    receipt = Purchases::Receive.call(
      order:, user:, idempotency_key: 'request-receipt-2',
      entries: [{ purchase_order_item_id: order.purchase_order_items.first.id,
                  delivered_quantity: 3, accepted_quantity: 3, damaged_quantity: 0 }]
    )
    line = receipt.goods_receipt_items.first

    post admin_goods_receipt_purchase_returns_path(receipt), params: {
      purchase_return: {
        reason: 'damaged',
        purchase_return_items_attributes: { '0' => {
          goods_receipt_item_id: line.id, quantity: 1
        } }
      }
    }

    purchase_return = organization.purchase_returns.order(:id).last
    expect(response).to redirect_to(admin_purchase_return_path(purchase_return))
    expect(purchase_return.purchase_return_items.first.quantity).to eq(1)

    post process_return_admin_purchase_return_path(purchase_return)

    expect(response).to redirect_to(admin_purchase_return_path(purchase_return))
    expect(purchase_return.reload).to be_processed
    expect(Inventory.find_by!(branch:, product:).stock).to eq(2)
  end

  it 'filters purchase requests by literal reference and branch' do
    request_record = PurchaseRequest.create!(organization:, branch:, requested_by: user, code: 'REQ-ALPHA')
    get admin_purchase_requests_path, params: { search: 'REQ-ALPHA', branch_id: branch.id }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(document.css('tbody a').map(&:text)).to include(request_record.code)
    expect(document.at_css('summary.delta-advanced-filter-trigger .products-filters__advanced-count').text).to eq('1')

    get admin_purchase_requests_path, params: { search: '%' }
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.catalog-list-empty-state[data-directory-state="no_matches"]')).to be_present
    expect(document.at_css('summary.delta-advanced-filter-trigger')).to be_present
  end

  it 'filters quotations by supplier and state and keeps the filters for recovery' do
    quotation = PurchaseQuotation.create!(organization:, supplier:, currency: supplier.currency, code: 'QT-ALPHA')
    get admin_purchase_quotations_path, params: { supplier_id: supplier.id, status: 'draft' }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(document.css('tbody a').map(&:text)).to include(quotation.code)
    expect(document.at_css('summary.delta-advanced-filter-trigger .products-filters__advanced-count').text).to eq('1')

    get admin_purchase_quotations_path, params: { status: 'accepted' }
    expect(Nokogiri::HTML(response.body).at_css('.catalog-list-empty-state[data-directory-state="no_matches"]'))
      .to be_present
  end

  it 'filters returns by reason and order reference' do
    order = submitted_order
    receipt = Purchases::Receive.call(
      order:, user:, idempotency_key: 'return-directory',
      entries: [{ purchase_order_item_id: order.purchase_order_items.first.id,
                  delivered_quantity: 2, accepted_quantity: 2, damaged_quantity: 0 }]
    )
    record = PurchaseReturn.create!(organization:, goods_receipt: receipt, requested_by: user, reason: :damaged)
    get admin_purchase_returns_path, params: { search: order.code, reason: 'damaged' }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(document.at_css("a[href='#{admin_purchase_return_path(record)}']")).to be_present
    expect(document.at_css('#purchase_returns_sort')).to be_present
    expect(document.at_css('#purchase_returns_per_page')).to be_present
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase_returns-help-directory'))
      .to be_present
    expect(document.at_css('#purchase_returns-help-directory .languages-help-mascot')).to be_present
    expect(document.at_css('summary.delta-advanced-filter-trigger .products-filters__advanced-count').text).to eq('1')

    get admin_purchase_returns_path, params: { reason: 'surplus' }
    expect(Nokogiri::HTML(response.body).at_css('.catalog-list-empty-state[data-directory-state="no_matches"]'))
      .to be_present
  end

  it 'keeps directory help but hides filters and pagination in all initially empty directories' do
    %w[purchase_requests purchase_quotations goods_receipts purchase_returns].each do |key|
      get public_send("admin_#{key}_path")
      document = Nokogiri::HTML(response.body)
      expect(response).to have_http_status(:ok)
      empty_state = document.at_css('.catalog-list-empty-state[data-directory-state="initial_empty"]')
      expect(empty_state).to be_present
      expect(empty_state.at_css('.catalog-list-empty-icon svg')).to be_present
      expect(empty_state.parent['class'].split).to include('rounded-xl', 'border-slate-200', 'shadow-sm')
      expect(document.at_css(".promotion-directory-title > .promotion-help ##{key}-help-directory")).to be_present
      expect(document.at_css("##{key}-help-directory .languages-help-mascot")).to be_present
      expect(document.at_css('.promotion-directory-filters')).to be_nil
      expect(document.at_css("##{key}_sort")).to be_nil
      expect(document.at_css("##{key}_per_page")).to be_nil
    end
  end

  it 'sorts and paginates requests without losing advanced filters' do
    6.times do |index|
      PurchaseRequest.create!(organization:, branch:, requested_by: user, code: "REQ-PAGE-#{index}",
                              needed_on: Date.current)
    end
    get admin_purchase_requests_path, params: {
      search: 'REQ-PAGE', branch_id: branch.id, needed_on: Date.current.iso8601,
      sort: 'code', direction: 'desc', per_page: 5
    }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expected = (1..5).to_a.reverse.map { |i| "REQ-PAGE-#{i}" }
    expect(document.css('tbody tr td:first-child a').map(&:text)).to eq(expected)
    expect(document.at_css('[data-purchase-results]')).to be_present
    expect(document.at_css('summary .products-filters__advanced-count').text).to eq('2')
    expect(document.at_css('#purchase_requests_per_page')).to be_present
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase_requests-help-directory'))
      .to be_present
    next_link = document.at_css('a.promotion-pagination-arrow')
    expect(next_link).to be_present
    query = Rack::Utils.parse_query(URI.parse(next_link['href']).query)
    expect(query).to include('page' => '2', 'branch_id' => branch.id.to_s, 'sort' => 'code', 'per_page' => '5')
    get next_link['href']
    expect(Nokogiri::HTML(response.body).css('tbody tr td:first-child a').map(&:text)).to eq(['REQ-PAGE-0'])
  end

  it 'applies quotation currency and date filters and preserves recovery controls' do
    quotation = PurchaseQuotation.create!(organization:, supplier:, currency: supplier.currency,
                                          valid_until: Date.tomorrow, code: 'QT-DATE')
    get admin_purchase_quotations_path, params: {
      currency_id: supplier.currency.id, valid_until: Date.tomorrow.iso8601
    }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(document.css('tbody tr td:first-child a').map(&:text)).to eq([quotation.code])
    expect(document.at_css('#purchase_quotations_sort')).to be_present
    expect(document.at_css('#purchase_quotations_per_page')).to be_present
    expect(document.at_css('.promotion-directory-title > .promotion-help #purchase_quotations-help-directory'))
      .to be_present

    get admin_purchase_quotations_path, params: { valid_until: Date.yesterday.iso8601 }
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.catalog-list-empty-state[data-directory-state="no_matches"]')).to be_present
    expect(document.at_css('.promotion-directory-filters')).to be_present
    expect(document.at_css('#purchase_quotations_sort')).to be_nil
    expect(document.at_css('#purchase_quotations_per_page')).to be_nil
  end

  it 'prefills an order from an approved request without creating another document' do
    request_record = PurchaseRequest.create!(organization:, branch:, requested_by: user, status: :approved)
    request_record.purchase_request_items.create!(product:, quantity: 9)

    get new_admin_purchase_order_path(purchase_request_id: request_record.id)

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#purchase_order_branch_id option[selected]')['value']).to eq(branch.id.to_s)
    expect(document.at_css('[data-nested-catalog-rows] input[name*="[quantity]"]')['value'].to_d).to eq(9)
    expect(organization.purchase_orders.count).to eq(0)
  end

  it 'offers the receiving form from the global catalogue and from an eligible order' do
    order = submitted_order
    get admin_goods_receipts_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(new_admin_goods_receipt_path)

    get new_admin_goods_receipt_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(order.code)

    get new_admin_goods_receipt_path, params: { purchase_order_id: order.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(admin_purchase_order_goods_receipts_path(order))
    expect(order.goods_receipts.count).to eq(0)

    get new_admin_purchase_order_goods_receipt_path(order)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(admin_purchase_order_goods_receipts_path(order))
  end

  it 'filters global receipts by supplier and branch while excluding unrelated orders' do
    order = submitted_order
    receipt = Purchases::Receive.call(
      order:, user:, idempotency_key: 'global-receipt-directory',
      entries: [{ purchase_order_item_id: order.purchase_order_items.first.id,
                  delivered_quantity: 2, accepted_quantity: 2, damaged_quantity: 0 }]
    )
    get admin_goods_receipts_path, params: { supplier_id: supplier.id, branch_id: branch.id }
    document = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(document.at_css("tbody a[href='#{admin_goods_receipt_path(receipt)}']")).to be_present
    expect(document.at_css('#goods_receipts_sort')).to be_present
    expect(document.at_css('#goods_receipts_per_page')).to be_present

    get admin_goods_receipts_path, params: { search: '%' }
    expect(Nokogiri::HTML(response.body).at_css('[data-directory-state="no_matches"]')).to be_present
  end

  it 'rejects over-receiving and preserves submitted notes and the operation key' do
    order = submitted_order
    post admin_purchase_order_goods_receipts_path(order), params: {
      idempotency_key: 'invalid-receiving-preview', notes: 'Delivery note',
      entries: { '0' => { purchase_order_item_id: order.purchase_order_items.first.id,
                          delivered_quantity: 5, accepted_quantity: 5, damaged_quantity: 0 } }
    }

    expect(response).to have_http_status(:unprocessable_content)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('input[name="idempotency_key"]')['value']).to eq('invalid-receiving-preview')
    expect(document.at_css('textarea[name="notes"]').text).to include('Delivery note')
    expect(order.goods_receipts.count).to eq(0)
    expect(Inventory.where(branch:, product:)).to be_empty
  end

  it 'previews return quantities without moving inventory and rejects excess quantities' do
    order = submitted_order
    receipt = Purchases::Receive.call(
      order:, user:, idempotency_key: 'return-origin-picker',
      entries: [{ purchase_order_item_id: order.purchase_order_items.first.id,
                  delivered_quantity: 2, accepted_quantity: 2, damaged_quantity: 0 }]
    )
    get new_admin_purchase_return_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(order.code)

    get new_admin_purchase_return_path, params: { goods_receipt_id: receipt.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(admin_goods_receipt_purchase_returns_path(receipt))
    expect(receipt.purchase_returns.count).to eq(0)

    post admin_goods_receipt_purchase_returns_path(receipt), params: {
      purchase_return: { reason: 'damaged', purchase_return_items_attributes: {
        '0' => { goods_receipt_item_id: receipt.goods_receipt_items.first.id,
                 quantity: 3, stock_disposition: 'accepted' }
      } }
    }
    expect(response).to have_http_status(:unprocessable_content)
    expect(receipt.purchase_returns.count).to eq(0)
    expect(Inventory.find_by!(branch:, product:).stock).to eq(2)
  end

  it 'uses a localized frame and an accessible skeleton in all purchasing directories' do
    %w[purchase_requests purchase_quotations purchase_orders goods_receipts purchase_returns].each do |key|
      frame_id = "admin_#{key}_list"
      get public_send("admin_#{key}_path"), headers: { 'Turbo-Frame' => frame_id }

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      frame = document.at_css("turbo-frame##{frame_id}")
      expect(frame['target']).to eq('_top')
      expect(frame['data-turbo-action']).to eq('advance')
      region = frame.ancestors('[data-controller="skeleton-loading"]').first
      expect(region['data-skeleton-loading-region-value']).to eq(frame_id)
      expect(region.at_css('[data-skeleton-loading-target="placeholder"][hidden] .delta-skeleton--table')).to be_present
      expect(region.at_css('[data-skeleton-loading-target="error"][hidden]')).to be_present
    end
  end

  it 'keeps receiving mutations full-page while selecting the order in its origin frame' do
    order = submitted_order
    frame_id = 'admin_goods_receipts_origin'
    get new_admin_goods_receipt_path
    document = Nokogiri::HTML(response.body)
    expect(document.at_css("turbo-frame##{frame_id} form[data-turbo-frame='#{frame_id}']")).to be_present

    get new_admin_goods_receipt_path, params: { purchase_order_id: order.id }, headers: { 'Turbo-Frame' => frame_id }
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    frame = document.at_css("turbo-frame##{frame_id}[target='_top']")
    expect(frame.at_css("form[action='#{admin_purchase_order_goods_receipts_path(order)}']")).to be_present
    expect(order.goods_receipts.count).to eq(0)

    get new_admin_goods_receipt_path, params: { purchase_order_id: order.id }
    expect(Nokogiri::HTML(response.body).at_css('main[data-loading-scope="purchases"]')).to be_present
  end

  it 'allows saving a separate returns page size' do
    patch admin_table_page_preference_path('purchase_returns'), params: { per_page: 5 }
    expect(response).to have_http_status(:no_content)
    expect(user.table_page_preferences.active_records.find_by!(organization:, table_key: 'purchase_returns').per_page)
      .to eq(5)
  end
end

# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Commercial catalog administration', type: :request do
  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')]) }
  let(:product) { create(:product, organization:, price: 100) }

  before do
    create(:organization_membership, user: administrator, organization:)
    create(:currency, code: 'MXN')
    sign_in administrator
  end

  it 'does not show pagination or page-size controls for empty price lists and promotions' do
    [admin_price_lists_path, admin_promotions_path].each do |path|
      get path

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('footer.catalog-list-pagination')).to be_nil
      expect(document.at_css('select[name="per_page"]')).to be_nil
    end
  end

  it 'offers active and historical currencies in both commercial filters' do
    unused = create(:currency, symbol: '€')
    historical = Currency.find_by!(code: 'MXN')
    organization.price_lists.create!(name: 'Historical list', currency: historical.code)
    organization.promotions.create!(name: 'Historical promotion', currency: historical.code)
    historical.update!(active: false)
    excluded = create(:currency, active: false)

    selectors = { admin_price_lists_path => '#price_lists_currency', admin_promotions_path => '#campaign_currency' }
    selectors.each do |url, selector|
      get url, params: { currency: unused.code }
      options = Nokogiri::HTML(response.body).css("#{selector} option").index_by { |option| option['value'] }

      expect(options.fetch(unused.code)['data-currency-symbol']).to eq('€')
      expect(options).to have_key(historical.code)
      expect(options).not_to have_key(excluded.code)
    end
  end

  it 'creates variants, conversions and alternate codes in the same product request' do
    post admin_products_path, params: { product: {
      name: 'Shirt', code: 'SHIRT', price: 100,
      product_variants_attributes: { '0' => { name: 'Blue M', sku: 'BLUE-M', size: 'M', color: 'Blue' } },
      product_presentations_attributes: { '0' => { name: 'Box', units: 12 } },
      product_barcodes_attributes: { '0' => { value: '7501001001001', symbology: 'ean13' } }
    } }
    expect(response).to have_http_status(:redirect)
    record = organization.products.find_by!(code: 'SHIRT')
    expect(record.product_variants.sole.options).to include('size' => 'M', 'color' => 'Blue')
    expect(record.product_presentations.sole.units).to eq(12)
    expect(record.product_barcodes.sole.organization_id).to eq(organization.id)
    get admin_products_path(search: '7501001001001')
    expect(response.body).to include('Shirt')
  end

  it 'renders redesigned price list views while preserving sorting, pagination and Deltin help' do
    list = organization.price_lists.create!(name: 'Showroom catalog', currency: 'MXN')
    list.price_list_items.create!(product:, price: 89)

    get admin_price_lists_path
    directory = Nokogiri::HTML(response.body)
    expect(directory.css('.pl-kpi').size).to eq(3)
    expect(directory.at_css('.pl-directory .pl-table')).to be_present
    expect(directory.at_css('form.promotion-directory-sort')).to be_present
    expect(directory.at_css('footer.catalog-list-pagination')).to be_present
    expect(directory.at_css('button[aria-controls="price-lists-help-directory"]')).to be_present
    expect(directory.at_css('button[aria-controls="price-lists-help-filters"]')).to be_present
    expect(directory.at_css('form.pl-filter-panel.promotion-directory-filters')).to be_present
    expect(directory.at_css('.pl-filter-panel .promotion-filter-grid')).to be_present
    expect(directory.at_css('.pl-filter-panel details.promotion-directory-advanced')).to be_present
    expect(directory.at_css('.pl-filter-panel .promotion-filter-submit')).to be_present

    [new_admin_price_list_path, edit_admin_price_list_path(list)].each do |path|
      get path
      editor = Nokogiri::HTML(response.body)
      expect(editor.at_css('.pl-form .pl-form-top')).to be_present
      expect(editor.at_css('.pl-items-toolbar [data-controller="price-list-lookup"]')).to be_present
      expect(editor.at_css('button[aria-controls="price-lists-help-general"]')).to be_present
      expect(editor.at_css('button[aria-controls="price-lists-help-period"]')).to be_present
      expect(editor.at_css('button[aria-controls="price-lists-help-items"]')).to be_present
      expect(editor.at_css('input#price_list_code[readonly]')).to be_present
    end

    get admin_price_list_path(list)
    detail = Nokogiri::HTML(response.body)
    expect(detail.at_css('.pl-detail-stats')).to be_present
    expect(detail.at_css('.pl-detail-item .pl-highlight-price')).to be_present
    expect(detail.at_css('.pl-detail-tooling [data-controller="commercial-preview"]')).to be_present
    expect(detail.at_css('button[aria-controls="price-lists-help-history"]')).to be_present
  end

  it 'keeps six compact columns and exposes full vigency while retaining sorting and pagination' do
    list = organization.price_lists.create!(name: 'Trade season', currency: 'MXN',
                                            customer_segment: 'Wholesale',
                                            starts_at: Time.zone.parse('2026-12-20 15:20'),
                                            ends_at: Time.zone.parse('2027-01-05 10:00'))
    list.price_list_items.create!(product:, price: 89)

    get admin_price_lists_path
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    table = document.at_css('.pl-directory .pl-table')
    expect(table.css('thead th').size).to eq(6)
    row = table.at_css('tbody tr')
    expect(row.xpath('./th | ./td').size).to eq(6)
    identity = row.at_css('th.pl-table-name')
    expect(identity.at_css('.pl-identity-meta').text).to include(list.code, 'MXN')
    expect(row.at_css('td.pl-period-cell').text.strip).to eq('20/12/2026 – 05/01/2027')
    expect(row.at_css('td.pl-period-cell')['title']).to be_present
    expect(row.at_css('td.pl-period-cell')['title']).not_to eq(row.at_css('td.pl-period-cell').text.strip)
    expect(row.at_css('td.pl-period-cell span')['aria-label']).to eq(row.at_css('td.pl-period-cell')['title'])
    expect(document.at_css('.pl-mobile-card .pl-identity-meta').text).to include(list.code, 'MXN')
    expect(document.at_css('form.promotion-directory-sort')).to be_present
    expect(document.at_css('footer.catalog-list-pagination')).to be_present
    expect(document.at_css('button[aria-controls="price-lists-help-directory"]')).to be_present
  end

  it 'renders open-ended validity correctly in the compact directory' do
    organization.price_lists.create!(name: 'Ongoing price list', currency: 'MXN',
                                     starts_at: Time.zone.parse('2027-01-05 09:00'))
    get admin_price_lists_path
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.pl-table .pl-period-cell').text.strip)
      .to eq(I18n.t('admin.price_lists_ui.from', date: '05/01/2027'))
  end

  it 'creates a price list, renders every screen and records price changes with their reason' do
    post admin_price_lists_path, params: { price_list: {
      name: 'Retail', code: 'RETAIL', currency: 'MXN', status: 'active',
      price_list_items_attributes: { '0' => { product_id: product.id, price: 90 } }
    } }
    expect(response).to have_http_status(:see_other)
    list = organization.price_lists.sole
    [admin_price_lists_path, new_admin_price_list_path, admin_price_list_path(list),
     edit_admin_price_list_path(list)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('translation_missing')
    end
    item = list.price_list_items.sole
    patch admin_price_list_path(list), params: { price_list: {
      price_list_items_attributes: { '0' => { id: item.id, product_id: product.id, price: 85 } }
    } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(item.reload.price).to eq(90)
    patch admin_price_list_path(list), params: { price_change_reason: 'Wholesale review', price_list: {
      price_list_items_attributes: { '0' => { id: item.id, product_id: product.id, price: 85 } }
    } }
    expect(response).to have_http_status(:see_other)
    expect(item.reload.price).to eq(85)
    expect(item.price_change_events.last).to have_attributes(previous_price: 90, new_price: 85,
                                                             reason: 'Wholesale review')
    delete admin_price_list_path(list)
    expect(list.reload).to be_archived
  end

  it 'creates a promotion, renders every screen and archives it without losing usage history' do
    post admin_promotions_path, params: { promotion: {
      name: 'Summer', code: 'SUMMER', currency: 'MXN', status: 'active', usage_limit: 10,
      promotion_conditions_attributes: { '0' => { kind: 'product', product_id: product.id } },
      promotion_benefits_attributes: { '0' => { kind: 'percentage', value: 15 } }
    } }
    expect(response).to have_http_status(:see_other)
    promotion = organization.promotions.sole
    [admin_promotions_path, new_admin_promotion_path, admin_promotion_path(promotion),
     edit_admin_promotion_path(promotion)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('translation_missing')
    end
    patch admin_promotion_path(promotion), params: { promotion: { name: 'Revised summer' } }
    expect(response).to have_http_status(:see_other)
    delete admin_promotion_path(promotion)
    expect(response).to have_http_status(:see_other)
    expect(promotion.reload).to be_archived
    expect(promotion.promotion_benefits.sole.value).to eq(15)
  end

  it 'marks mandatory fields but lets Rails validate them instead of HTML5' do
    get new_admin_price_list_path

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    form = document.at_css('form[action="/admin/price_lists"]')
    expect(form['novalidate']).to be_present
    expect(document.at_css("label[for='price_list_name'] .text-rose-600")).to be_present
    expect(document.at_css('#price_list_name')['required']).to be_nil
    expect(form.at_css('input[name="price_list[code]"]:not([readonly]):not([disabled])')).to be_nil
  end

  it 'shows the required name error beside its field without a duplicate summary' do
    post admin_price_lists_path, params: { price_list: { name: '', code: '', currency: 'MXN', status: 'draft' } }

    expect(response).to have_http_status(:unprocessable_content)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.catalog-error')).to be_nil
    expect(document.text).not_to include(I18n.t('admin.catalog_design.fix_errors'))
    expect(document.at_css('#price_list_name_error')).to be_present
    expect(document.at_css('#price_list_code_error')).to be_nil
  end

  it 'previews prices without consuming promotions or accepting a foreign option' do
    get quote_admin_product_path(product), params: { quantity: 2 }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('total' => '200.0')
    expect(PromotionRedemption.count).to eq(0)
    get quote_admin_product_path(product), params: { quantity: 0 }
    expect(response).to have_http_status(:unprocessable_content)
    foreign = create(:product).product_presentations.create!(name: 'Other', units: 12)
    get quote_admin_product_path(product), params: { presentation_id: foreign.id }
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body).to include('error' => I18n.t('admin.catalog_design.invalid_quote'))
  end

  it 'does not permit a nested row to move from another product or tenant' do
    foreign = create(:product).product_variants.create!(name: 'Foreign')
    patch admin_product_path(product), params: { product: {
      product_variants_attributes: { '0' => { id: foreign.id, name: 'Stolen' } }
    } }
    expect(response).to redirect_to(admin_products_path)
    expect(foreign.reload.name).to eq('Foreign')
  end

  it 'keeps older price requests accessible through the complete paginated history' do
    oldest = product.price_change_events.create!(organization:, actor: administrator, status: 'pending',
                                                 new_price: 110, previous_price: 100, currency: 'MXN',
                                                 reason: 'Oldest pending request')
    11.times do |number|
      product.price_change_events.create!(organization:, actor: administrator, status: 'approved',
                                          approved_by: administrator, approved_at: Time.current,
                                          new_price: 100, previous_price: 100, currency: 'MXN',
                                          reason: "Recent review #{number}")
    end
    get admin_product_path(product, page: -1, per_page: 5)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('table-per-page-product_price_history')
    expect(response.body).not_to include('Oldest pending request')
    get admin_product_path(product, page: 999, per_page: 5)
    expect(response.body).to include('Oldest pending request')
    expect(response.body).to include(admin_price_change_event_path(oldest, decision: 'approved'))
    expect(response.body).to include('12 · 3 / 3')
  end

  it 'retires secondary barcodes logically and allows their values to be reused' do
    product.update!(barcode: 'PRIMARY-RETAINED')
    secondary = product.product_barcodes.create!(organization:, value: 'SECONDARY-RETIRED',
                                                 symbology: 'code128', primary: false)

    patch admin_product_path(product), params: { product: {
      product_barcodes_attributes: {
        '0' => { id: secondary.id, _destroy: '1' }
      }
    } }

    expect(response).to have_http_status(:redirect)
    expect(ProductBarcode.where(id: secondary.id)).not_to exist
    expect(ProductBarcode.with_deleted.find(secondary.id).deleted_at).to be_present
    expect(product.reload.product_barcodes).not_to include(secondary)
    replacement = create(:product, organization:).product_barcodes.create!(
      organization:, value: 'SECONDARY-RETIRED', symbology: 'code128'
    )
    expect(replacement).to be_persisted
  end

  it 'does not allow the primary barcode to be retired through nested attributes' do
    product.update!(barcode: 'PRIMARY-PROTECTED')
    primary = product.product_barcodes.find_by!(primary: true)

    patch admin_product_path(product), params: { product: {
      product_barcodes_attributes: { '0' => { id: primary.id, _destroy: '1' } }
    } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(primary.reload).to be_primary
    expect(primary.deleted_at).to be_nil
  end

  it 'keeps the primary scanner code synchronized when nested parameters attempt to change it' do
    product.update!(barcode: 'PRIMARY-CODE')
    code = product.product_barcodes.find_by!(primary: true)
    patch admin_product_path(product), params: { product: {
      product_barcodes_attributes: { '0' => { id: code.id, value: 'DIVERGENT-CODE' } }
    } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(code.reload.value).to eq('PRIMARY-CODE')
    expect(product.reload.barcode).to eq('PRIMARY-CODE')
    patch admin_product_path(product), params: { product: { barcode: 'REPLACEMENT-CODE' } }
    expect(response).to have_http_status(:redirect)
    expect(product.reload.product_barcodes.find_by!(primary: true).value).to eq('REPLACEMENT-CODE')
  end
end

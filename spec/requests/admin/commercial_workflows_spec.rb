# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Independent commercial catalog workflows', type: :request do
  let(:organization) { create(:organization) }
  let(:user) { create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')]) }
  let(:product) { create(:product, organization:, price: 100) }
  let(:offer) do
    organization.promotions.create!(name: 'Draft campaign', currency: 'MXN',
                                    promotion_benefits_attributes: [{ kind: 'percentage', value: 10 }])
  end

  before do
    create(:organization_membership, user:, organization:)
    create(:currency, code: 'MXN')
    sign_in user
  end

  it 'generates draft list identity and ignores forged lifecycle and code attributes' do
    post admin_price_lists_path, params: { price_list: { name: 'Trade list', code: 'FORGED', status: 'active' } }
    expect(response).to have_http_status(:see_other)
    list = organization.price_lists.sole
    expect(list).to be_draft
    expect(list.code).to match(/\ALP-\d{6}\z/)
    original_code = list.code
    patch admin_price_list_path(list), params: { price_list: { name: 'Rename', code: 'OTHER', status: 'archived' } }
    expect(list.reload).to have_attributes(name: 'Rename', code: original_code, status: 'draft')
    events = FinancialAuditEvent.where(organization:, subject_type: 'PriceList', subject_id: list.id, actor: user)
    expect(events.order(:id).pluck(:event)).to eq(%w[price_list.create price_list.update])
  end

  it 'records campaign changes only when the whole write succeeds' do
    post admin_promotions_path, params: { promotion: { name: 'Campaign audit', currency: 'MXN' } }
    promotion = organization.promotions.sole
    events = FinancialAuditEvent.where(organization:, subject_type: 'Promotion', subject_id: promotion.id, actor: user)
    expect(events.pluck(:event)).to eq(['promotion.create'])
    patch admin_promotion_path(promotion), params: { promotion: { name: 'Campaign revised', usage_limit: 0 } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(events.count).to eq(1)
    patch admin_promotion_path(promotion), params: { promotion: { name: 'Campaign revised' } }
    expect(events.order(:id).pluck(:event)).to eq(%w[promotion.create promotion.update])
  end

  it 'audits nested promotion benefit and condition edits without exposing values' do
    post admin_promotions_path, params: { promotion: {
      name: 'Audited promotion', currency: 'MXN',
      promotion_benefits_attributes: { '0' => { kind: 'percentage', value: 10 } },
      promotion_conditions_attributes: { '0' => { kind: 'min_quantity', quantity: 2 } }
    } }
    record = organization.promotions.sole
    benefit = record.promotion_benefits.sole
    condition = record.promotion_conditions.sole
    created = FinancialAuditEvent.where(subject_type: 'Promotion', subject_id: record.id).order(:id).last
    associations = created.details.fetch('associations')
    expect(associations.fetch('promotion_benefits').fetch('created')).to include(benefit.id)
    expect(associations.fetch('promotion_conditions').fetch('created')).to include(condition.id)

    patch admin_promotion_path(record), params: { promotion: {
      promotion_benefits_attributes: { '0' => { id: benefit.id, kind: 'percentage', value: 15 } },
      promotion_conditions_attributes: { '0' => { id: condition.id, _destroy: '1' } }
    } }
    expect(response).to have_http_status(:see_other)
    updated = FinancialAuditEvent.where(subject_type: 'Promotion', subject_id: record.id).order(:id).last
    associations = updated.details.fetch('associations')
    expect(associations.fetch('promotion_benefits').fetch('updated'))
      .to include(include('id' => benefit.id, 'fields' => ['value']))
    expect(associations.fetch('promotion_conditions').fetch('removed')).to include(condition.id)
    expect(updated.details.to_s).not_to include('15.0')
  end

  it 'runs explicit lifecycle operations and prevents updates to archived data' do
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'activate' }
    expect(offer.reload).to be_active
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'pause' }
    expect(offer.reload).to be_paused
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'resume' }
    expect(offer.reload).to be_active
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'archive' }
    expect(offer.reload).to be_archived
    patch admin_promotion_path(offer), params: { promotion: { name: 'Forbidden' } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(offer.reload.name).to eq('Draft campaign')
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'duplicate' }
    copy = organization.promotions.where.not(id: offer.id).sole
    expect(response).to redirect_to(admin_promotion_path(copy))
    expect(copy).to be_draft
    expect(copy.code).not_to eq(offer.code)
  end

  it 'rejects unsupported lifecycle actions and foreign member IDs' do
    patch transition_admin_promotion_path(offer), params: { commercial_action: 'update' }
    expect(response).to have_http_status(:bad_request)
    foreign = Promotion.create!(organization: create(:organization), name: 'Foreign', currency: 'MXN')
    patch transition_admin_promotion_path(foreign), params: { commercial_action: 'archive' }
    expect(response).to have_http_status(:not_found)
    expect(foreign.reload).to be_draft
  end

  it 'scopes scanner lookups, selectable options and costs to the authorized context' do
    variant = product.product_variants.create!(name: 'Blue', sku: 'SCAN-ALPHA')
    product.product_variants.create!(name: 'Old', status: 'inactive')
    create(:product, organization: create(:organization), name: 'SCAN-ALPHA')
    get products_lookup_admin_price_lists_path, params: { q: 'SCAN-ALPHA' }
    expect(response.parsed_body.fetch('products').sole).to include('id' => product.id, 'currency' => 'MXN',
                                                                   'variants' => [{ 'id' => variant.id,
                                                                                    'name' => variant.name }])
    reader = create(:user, :english)
    create(:organization_membership, user: reader, organization:)
    role = create(:system_role, :system)
    create(:user_role, user: reader, system_role: role)
    GranularPermissionCatalog.sync!
    %w[price_lists.access price_lists.index].each do |code|
      create(:system_role_permission, system_role: role, permission: Permission.find_by!(code:))
    end
    sign_in reader
    get products_lookup_admin_price_lists_path, params: { q: variant.sku }
    expect(response.parsed_body.fetch('products').sole).not_to have_key('cost')
    get products_lookup_admin_promotions_path, params: { q: variant.sku }
    expect(response).to have_http_status(:forbidden)
    list = organization.price_lists.create!(name: 'Private list', currency: 'MXN')
    patch transition_admin_price_list_path(list), params: { commercial_action: 'archive' }
    expect(response).to have_http_status(:forbidden)
    expect(list.reload).to be_draft
  end

  it 'omits foreign categories from searches and validation responses' do
    local = create(:category, organization:, name: 'Shared prefix local')
    create(:category, organization:, name: 'Shared prefix old', status: 'inactive')
    foreign = create(:category, organization: create(:organization), name: 'Shared prefix private')
    get categories_lookup_admin_promotions_path, params: { q: 'Shared prefix' }
    expect(response.parsed_body.fetch('categories').sole.fetch('id')).to eq(local.id)
    patch admin_promotion_path(offer), params: { promotion: {
      promotion_conditions_attributes: { '0' => { kind: 'category', category_id: foreign.id } }
    } }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(foreign.name)
    expect(offer.reload.promotion_conditions).to be_empty
  end

  it 'preserves campaign fields and active selections when validation fails' do
    post admin_promotions_path, params: { promotion: {
      name: 'Retained campaign', usage_limit: 0, currency: 'MXN',
      promotion_conditions_attributes: { '0' => { kind: 'product', product_id: product.id } }
    } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include('Retained campaign', product.name)
    expect(organization.promotions).to be_empty
  end

  it 'explains an ineligible draft preview without consuming a promotion' do
    offer.promotion_conditions.create!(kind: 'min_quantity', quantity: 3)
    expect do
      get preview_admin_promotion_path(offer), params: { product_id: product.id, quantity: 1 }
    end.not_to change(PromotionRedemption, :count)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('promotion' => nil,
                                            'explanation' => 'The minimum quantity is not met.')
  end

  it 'previews one draft campaign without creating a redemption and rejects foreign options' do
    expect do
      get preview_admin_promotion_path(offer), params: { product_id: product.id, quantity: 2 }
    end.not_to change(PromotionRedemption, :count)
    expect(response.parsed_body).to include('currency' => 'MXN', 'promotion' => offer.name)
    expect(response.parsed_body.fetch('total').to_d).to eq(180)
    get preview_admin_promotion_path(offer), params: { product_id: product.id, quantity: { units: 2 } }
    expect(response).to have_http_status(:unprocessable_content)
    foreign = create(:product).product_variants.create!(name: 'Other')
    get preview_admin_promotion_path(offer), params: { product_id: product.id, variant_id: foreign.id }
    expect(response).to have_http_status(:not_found)
  end

  it 'combines effective status, validity, audience, benefit and usage filters before pagination' do
    category = create(:category, organization:)
    offer.update!(status: 'active', starts_at: 1.day.from_now, usage_limit: 2,
                  promotion_conditions_attributes: [{ kind: 'customer_segment', customer_segment: 'Trade' },
                                                    { kind: 'product', product: }, { kind: 'category', category: }])
    organization.promotions.create!(name: 'Different campaign', currency: 'MXN')
    get admin_promotions_path, params: { status: 'scheduled', validity: 'upcoming', benefit_kind: 'percentage',
                                         usage: 'available', product_id: product.id, category_id: category.id,
                                         currency: 'MXN', customer_segment: 'Trade', page: 100 }
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(offer.name)
    expect(response.body).not_to include('Different campaign')
    get admin_promotions_path, params: { usage: 'exhausted' }
    expect(response.body).not_to include(offer.name)
  end

  it 'evaluates global usage and expiration in the same order as a displayed campaign' do
    offer.update!(status: 'active', usage_limit: 1)
    offer.promotion_redemptions.create!(organization:, product:, quantity: 1, discount: 10, idempotency_key: 'last-use')
    get admin_promotions_path, params: { status: 'exhausted', usage: 'exhausted' }
    expect(response.body).to include(offer.name)
    offer.update!(ends_at: 1.hour.ago)
    get admin_promotions_path, params: { status: 'exhausted' }
    expect(response.body).not_to include(offer.name)
    get admin_promotions_path, params: { status: 'expired', usage: 'exhausted' }
    expect(response.body).to include(offer.name)
  end

  it 'finds included promotion targets and partial customer segments' do
    category = create(:category, organization:)
    offer.update!(promotion_conditions_attributes: [{ kind: 'product', product: },
                                                    { kind: 'category', category: },
                                                    { kind: 'customer_segment', customer_segment: 'Wholesale Trade' }])
    organization.promotions.create!(name: 'Unrelated promotion', currency: 'MXN')

    get admin_promotions_path, params: { product_id: product.id, category_id: category.id, customer_segment: 'trade' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(offer.name)
    expect(response.body).not_to include('Unrelated promotion')
  end

  it 'does not confuse excluded-only products with included products in directory filters' do
    excluded = create(:product, organization:)
    offer.update!(promotion_conditions_attributes: [{ kind: 'excluded_product', product: excluded }])
    get admin_promotions_path, params: { product_id: excluded.id }
    expect(Nokogiri::HTML(response.body).css('.promotion-directory-row')).to be_empty
  end

  it 'shows a scoped promotion overview and the same percentage icon in the sidebar and heading' do
    offer.update!(status: 'active')
    organization.promotions.create!(name: 'Paused campaign', currency: 'MXN', status: 'paused')
    organization.promotions.create!(name: 'Future campaign', currency: 'MXN', status: 'active',
                                    starts_at: 2.days.from_now,
                                    promotion_benefits_attributes: [{ kind: 'percentage', value: 10 }])
    Promotion.create!(organization: create(:organization), name: 'Foreign campaign', currency: 'MXN')
    get admin_promotions_path, params: { status: 'active', per_page: 5 }
    document = Nokogiri::HTML(response.body)
    expect(document.css('[data-campaign-metric] strong').map { |node| node.text.strip }).to eq(%w[3 1 1 1])
    expect(document.at_css('[data-campaign-metric="active"]')['aria-current']).to eq('true')
    sidebar = document.at_css('svg[data-sidebar-icon="promotions"]')
    heading = document.at_css('svg[data-promotion-icon]')
    expect(sidebar.element_children.map(&:to_html)).to eq(heading.element_children.map(&:to_html))
    expect(sidebar['stroke-width']).to eq('1.7')
    expect(heading['stroke-width']).to eq('1.7')
    expect(heading['stroke-linecap']).to eq('round')
    expect(heading['stroke-linejoin']).to eq('round')
    expect(heading.css('circle').size).to eq(2)
    expect(document.at_css('#promotion-help-filters .promotion-help-example').text).to include('Clear all')
    expect(document.at_css('.promotion-pagination-arrow[aria-disabled="true"] svg path')['d']).to eq('m15 18-6-6 6-6')
  end

  it 'renders the approved prototype metric, benefit and action icons' do
    offer
    organization.promotions.create!(name: 'Fixed offer', currency: 'MXN',
                                    promotion_benefits_attributes: [{ kind: 'fixed_amount', value: 20 }])
    get admin_promotions_path
    document = Nokogiri::HTML(response.body)
    expected_metric_paths = [
      'M3 3h9l10 10-9 9L3 12z', 'm5 12 4 4L19 6', 'M7 3v4m10-4v4M3 10h18', 'M9 5v14M15 5v14'
    ]
    expect(document.css('.promotion-metric-icon svg path').pluck('d')).to eq(expected_metric_paths)
    expect(document.css('.promotion-campaign-symbol svg path').pluck('d'))
      .to contain_exactly('m5 19 14-14', 'M5 12h1m12 0h1')
    expect(document.at_css('[data-promotion-row-actions] svg path')['d'])
      .to eq('M2 12s4-7 10-7 10 7 10 7-4 7-10 7-10-7-10-7z')
    expect(document.at_css("a[href='#{edit_admin_promotion_path(offer)}'] svg path")['d'])
      .to eq('m4 16 12-12 4 4L8 20H4zM13 7l4 4')
    expect(document.at_css('[data-promotion-row-actions] button svg path')['d'])
      .to eq('M3 4h18v5H3zM5 9v12h14V9M9 13h6')
  end

  it 'uses prototype section and lifecycle icons in the promotion detail and editor' do
    get admin_promotion_path(offer)
    detail = Nokogiri::HTML(response.body)
    expect(detail.at_css('[aria-labelledby="commercial-preview-heading"] .catalog-icon path')['d'])
      .to eq('M2 12s4-7 10-7 10 7 10 7-4 7-10 7-10-7-10-7z')
    expect(detail.at_css('[data-section-help-trigger] svg path')['d'])
      .to eq('M9.1 9a3 3 0 0 1 5.8 1c0 2-3 2.3-3 4m.1 3h.01')
    expect(detail.css('.promotion-lifecycle-action svg path').pluck('d'))
      .to include('m7 4 14 8-14 8z', 'M3 4h18v5H3zM5 9v12h14V9M9 13h6')
    get edit_admin_promotion_path(offer)
    editor = Nokogiri::HTML(response.body)
    expect(editor.at_css('[aria-labelledby="campaign-limits-title"] .catalog-icon circle')['cx']).to eq('9')
    expect(editor.at_css('.promotion-date-trigger svg path')['d']).to eq('M7 3v4m10-4v4M3 10h18')
    expect(editor.at_css('.promotion-form button[type="submit"] svg path')['d']).to eq('m5 12 4 4L19 6')
    expect(editor.css('.promotion-editor-column').size).to eq(2)
    expect(editor.at_css('[aria-labelledby="campaign-status-title"] .catalog-icon path')['d']).to eq('M12 11v6m0-10v.5')
  end

  it 'offers permitted row actions and archives without deleting the promotion' do
    offer
    get admin_promotions_path
    document = Nokogiri::HTML(response.body)
    actions = document.at_css('[data-promotion-row-actions]')
    expect(actions.at_css("a[href='#{admin_promotion_path(offer)}']")).to be_present
    expect(actions.at_css("a[href='#{edit_admin_promotion_path(offer)}']")).to be_present
    expect(actions.at_css('input[name="_method"]')['value']).to eq('delete')
    expect { delete admin_promotion_path(offer) }.not_to change(Promotion, :count)
    expect(offer.reload).to be_archived
    get admin_promotions_path
    actions = Nokogiri::HTML(response.body).at_css('[data-promotion-row-actions]')
    expect(actions.css('a').size).to eq(1)
    expect(actions.css('form')).to be_empty
  end

  it 'does not render edit or archive operations for a promotion reader' do
    offer
    reader = create(:user, :english)
    create(:organization_membership, user: reader, organization:)
    role = create(:system_role, :system)
    create(:user_role, user: reader, system_role: role)
    GranularPermissionCatalog.sync!
    %w[promotions.access promotions.index promotions.show].each do |code|
      create(:system_role_permission, system_role: role, permission: Permission.find_by!(code:))
    end
    sign_in reader
    get admin_promotions_path
    expect(response).to have_http_status(:ok)
    actions = Nokogiri::HTML(response.body).at_css('[data-promotion-row-actions]')
    expect(actions.css('a').pluck('href')).to eq([admin_promotion_path(offer)])
    expect(actions.css('form')).to be_empty
    delete admin_promotion_path(offer)
    expect(response).to have_http_status(:forbidden)
    expect(offer.reload).to be_draft
  end

  it 'keeps the directory context when saving a promotion and going back' do
    context = { search: 'Draft', status: 'draft', sort: 'name', direction: 'desc', page: 2, per_page: 5 }
    patch admin_promotion_path(offer, context), params: { promotion: { name: 'Draft reviewed' } }
    expect(response).to redirect_to(admin_promotion_path(offer, context))
    follow_redirect!
    link = Nokogiri::HTML(response.body).css('a.catalog-button').find { |node| node.text.strip == 'Back to list' }
    expect(link['href']).to eq(admin_promotions_path(context))
  end

  %i[price_lists promotions].each do |resource|
    it "paginates #{resource} with the catalog footer and retains filters and sorting" do
      12.times do |index|
        organization.public_send(resource).create!(name: format('Demo %02d', index + 1), currency: 'MXN')
      end
      organization.public_send(resource).create!(name: 'Unrelated', currency: 'MXN')
      path = public_send("admin_#{resource}_path")

      get path, params: { search: 'Demo', sort: 'name', direction: 'asc', per_page: 10 }
      document = Nokogiri::HTML(response.body)
      footer = document.at_css('section > footer.catalog-list-pagination')
      selected = footer.at_css("[data-controller='delta-select'] select##{resource}_per_page option[selected]")
      expect(selected['value']).to eq('10')
      expect(footer.at_css('[aria-current="page"]').text).to eq('1')
      expect(response.body).to include('Demo 01', 'Demo 10')
      expect(response.body).not_to include('Demo 11', 'Unrelated')
      next_page = footer.css('a').find { |link| link.text.strip == '2' }
      get next_page['href']
      expect(request.query_parameters).to include('search' => 'Demo', 'sort' => 'name', 'direction' => 'asc',
                                                  'per_page' => '10', 'page' => '2')
      expect(response.body).to include('Demo 11', 'Demo 12')
      expect(response.body).not_to include('Demo 01', 'Unrelated')
      expect(Nokogiri::HTML(response.body).at_css('.catalog-list-pagination [aria-current="page"]').text).to eq('2')
    end
  end
end

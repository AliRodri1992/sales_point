# frozen_string_literal: true

module CatalogDesignHelper
  CATALOG_TITLE_KEYS = {
    'admin/taxes' => 'admin.taxes.title',
    'admin/categories' => 'admin.categories.index.title',
    'admin/languages' => 'admin.languages.index.title',
    'admin/products' => 'admin.products.index.title',
    'admin/units_of_measure' => 'admin.units_of_measure.index.title'
  }.freeze

  # Keep browser tabs stable across a module's index, detail and editor pages.
  # Catalogs, Commercial, Configuration and Purchasing share this convention
  # without duplicating prefixes from individual view titles.
  SECTION_TITLE_KEYS = {
    'admin/clients' => 'admin.clients.index.title',
    'admin/suppliers' => 'admin.suppliers.index.title',
    'admin/supplier_contacts' => 'admin.suppliers.index.title',
    'admin/supplier_addresses' => 'admin.suppliers.index.title',
    'admin/supplier_bank_accounts' => 'admin.suppliers.index.title',
    'admin/supplier_products' => 'admin.suppliers.index.title',
    'admin/supplier_schedules' => 'admin.suppliers.index.title',
    'admin/inventory_overview' => 'admin.inventory.overview_title',
    'admin/inventories' => 'admin.inventory.overview_title',
    'admin/inventory_lots' => 'admin.purchases.lot_traceability',
    'admin/demo_requests' => 'admin.demo_requests.index.title',
    'admin/account_payables' => 'admin.accounts_payable.breadcrumbs.payables',
    'admin/supplier_invoices' => 'admin.accounts_payable.breadcrumbs.invoices',
    'admin/supplier_payments' => 'admin.accounts_payable.breadcrumbs.payments',
    'admin/supplier_credit_notes' => 'admin.accounts_payable.breadcrumbs.credits',
    'admin/incidents' => 'incidents.group',
    'admin/purchase_requests' => 'admin.purchases.requests',
    'admin/purchase_quotations' => 'admin.purchases.quotations',
    'admin/purchase_orders' => 'admin.purchases.orders',
    'admin/goods_receipts' => 'admin.purchases.receipts',
    'admin/purchase_returns' => 'admin.purchases.returns',
    'admin/price_lists' => 'admin.catalog_design.price_lists',
    'admin/promotions' => 'admin.catalog_design.promotions',
    'admin/general_settings' => 'admin.general_settings.title',
    'system_roles' => 'admin.system_roles.index.title',
    'admin/branches' => 'admin.branches.index.title',
    'admin/users' => 'admin.users.index.title',
    'admin/user_invitations' => 'admin.users.index.title',
    'admin/user_restorations' => 'admin.users.index.title',
    'admin/user_statuses' => 'admin.users.index.title',
    'admin/email_templates' => 'admin.email_templates.title',
    'admin/email_branding_settings' => 'admin.email_templates.title',
    'admin/email_sender_settings' => 'admin.email_templates.title'
  }.freeze

  def catalog_directory_state(unfiltered_count: controller.view_assigns['unfiltered_count'],
                              total_count: controller.view_assigns['total_count'])
    CatalogDirectoryState.new(unfiltered_count:, total_count:)
  end

  def catalog_filters_visible?(unfiltered_count = controller.view_assigns['unfiltered_count'])
    catalog_directory_state(unfiltered_count:, total_count: 0).filters_visible?
  end

  def catalog_results_visible?(total_count = controller.view_assigns['total_count'])
    catalog_directory_state(unfiltered_count: total_count, total_count:).results?
  end

  # Turbo disables the submitter and restores its label after a GET finishes.
  # Preserve module-specific data attributes (including Turbo Frame targets).
  def catalog_filter_button(content = nil, **options, &)
    data = options.delete(:data) || {}
    button_tag(content || t('admin.catalog_design.filter'),
               options.merge(data: data.merge(turbo_submits_with: t('admin.catalog_directory.filtering'))), &)
  end

  def catalog_module_page_title
    key = CATALOG_TITLE_KEYS[controller_path] || SECTION_TITLE_KEYS[controller_path]
    "Delta POS | #{t(key)}" if key
  end

  def catalog_heading(title, subtitle, icon: 'squares-2x2', id: nil)
    content_tag(:header, class: 'catalog-card-heading') do
      safe_join([
                  content_tag(:span, delta_icon(icon, class: 'size-5'), class: 'catalog-icon', aria: { hidden: true }),
                  content_tag(:div, safe_join([content_tag(:h2, title, id: id), content_tag(:p, subtitle)]))
                ])
    end
  end

  def catalog_errors(record)
    messages = record.errors[:base].uniq
    return if messages.empty?

    content_tag(:div, class: 'rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-700',
                      role: 'alert') do
      safe_join(messages.map { |message| content_tag(:p, message) })
    end
  end

  def catalog_field(form, attribute, type: :text_field, label: nil, **options)
    record = form.object
    label ||= t("admin.catalog_design.#{attribute}")
    error_id = "#{form.field_id(attribute)}_error"
    aria = options.fetch(:aria, {}).merge(invalid: record.errors[attribute].any?)
    aria[:describedby] = error_id if record.errors[attribute].any?
    content_tag(:div, class: 'catalog-field') do
      safe_join([form.label(attribute, label),
                 form.public_send(type, attribute, **options.except(:aria), aria:),
                 error_message_for(record, attribute, error_id:)])
    end
  end

  def catalog_select(form, attribute, choices, label: nil, include_blank: true)
    label ||= t("admin.catalog_design.#{attribute}")
    error_id = "#{form.field_id(attribute)}_error"
    aria = { invalid: form.object.errors[attribute].any? }
    aria[:describedby] = error_id if form.object.errors[attribute].any?
    content_tag(:div, class: 'catalog-field') do
      safe_join([form.label(attribute, label),
                 form.select(attribute, choices, { include_blank: }, aria:),
                 error_message_for(form.object, attribute, error_id:)])
    end
  end

  def catalog_reference_choices(scope, selected_id, label: :name)
    records = scope.to_a
    retained = catalog_retained_reference(scope, selected_id, records)
    records << retained if retained
    records.map { |record| [record.public_send(label), record.id] }
  end

  def catalog_retained_reference(scope, selected_id, records)
    return if selected_id.blank? || records.any? { |record| record.id == selected_id }

    record = scope.klass.with_deleted.find_by(id: selected_id)
    return unless record

    record if catalog_reference_visible?(record)
  end

  def catalog_reference_visible?(record)
    return true unless record.is_a?(Category) || record.is_a?(Tax)

    current_organization && record.organization_id == current_organization.id
  end

  def product_money(amount, currency: nil)
    code = currency.presence || product_currency_code
    unit = { 'MXN' => '$', 'USD' => '$', 'EUR' => '€', 'KRW' => '₩' }.fetch(code, '')
    "#{number_to_currency(amount, unit:)} #{code}"
  end

  def product_currency_code
    return 'MXN' unless current_organization

    settings = current_organization.organization_settings.active_records.first
    @product_currency_code ||= settings&.base_currency&.code || 'MXN'
  end

  def product_image_form_token(product)
    return unless product.image.attached? && product.image.blob.persisted?
    return product.image.blob.signed_id if product.persisted? && product.attachment_changes['image'].nil?

    Products::ImageUpload.token(product.image.blob, organization: current_organization, user: current_user)
  end

  def catalog_status(active, scope: 'admin.products.statuses')
    content_tag(:span, t("#{scope}.#{active ? 'active' : 'inactive'}"),
                class: "catalog-status #{'catalog-status-inactive' unless active}")
  end
end

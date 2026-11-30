module ApplicationHelper
  include BreadcrumbsHelper
  include PaginationHelper
  include DeltaIconsHelper
  include SupplierPhoneIconHelper
  include FormValidationHelper

  AVATAR_COLORS = [
    { classes: 'bg-blue-100 text-blue-600', style: 'background-color:#dbeafe;color:#2563eb' },
    { classes: 'bg-emerald-100 text-emerald-600', style: 'background-color:#d1fae5;color:#059669' },
    { classes: 'bg-amber-100 text-amber-600', style: 'background-color:#fef3c7;color:#d97706' },
    { classes: 'bg-rose-100 text-rose-600', style: 'background-color:#ffe4e6;color:#e11d48' },
    { classes: 'bg-violet-100 text-violet-600', style: 'background-color:#ede9fe;color:#7c3aed' },
    { classes: 'bg-cyan-100 text-cyan-600', style: 'background-color:#cffafe;color:#0891b2' }
  ].freeze

  def user_avatar_theme(user)
    AVATAR_COLORS[user.id % AVATAR_COLORS.size]
  end

  def user_avatar_colors(user) = user_avatar_theme(user)[:classes]

  def user_avatar_style(user) = user_avatar_theme(user)[:style]

  def onboarding_progress_for_current_user
    return unless current_user

    organization = current_user.organizations.active_records.first
    return unless organization && !organization.onboarding_completed?

    Onboarding::ProgressCalculator.call(organization)
  end

  def onboarding_pending?
    progress = onboarding_progress_for_current_user
    progress.present? && progress[:percentage] < 100
  end

  def onboarding_section_complete?(section)
    progress = onboarding_progress_for_current_user
    return true unless progress

    progress[:sections].find { |item| item[:key].to_sym == section.to_sym }&.fetch(:percentage, 100) == 100
  end

  SIDEBAR_CONTROLLER_GROUPS = {
    'products' => %w[price_change_events product_images],
    'suppliers' => %w[supplier_addresses supplier_contacts supplier_schedules supplier_documents
                      supplier_bank_accounts supplier_offers supplier_fiscal_information supplier_commercial_data],
    'purchase_orders' => %w[goods_receipts purchase_requests purchase_quotations],
    'account_payables' => %w[supplier_invoices supplier_payments supplier_credit_notes],
    'inventory_overview' => %w[inventories inventory_lots]
  }.freeze

  def sidebar_item_active?(controller)
    key = controller.to_s
    controller_name == key || SIDEBAR_CONTROLLER_GROUPS.fetch(key, []).include?(controller_name)
  end

  def sidebar_role_label(user)
    user.display_role_name.presence ||
      t(user.admin? ? 'admin.shared.sidebar.role_admin' : 'admin.shared.sidebar.role_user')
  end

  def sidebar_link_classes(controller, variant: :default)
    active = sidebar_item_active?(controller)
    shared = 'flex items-center gap-3 rounded-xl text-sm transition ' \
             'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-emerald-600'
    spacing = variant == :submenu ? 'px-3 py-2' : 'px-3 py-2.5'
    return "#{shared} #{spacing} bg-emerald-700 font-semibold text-white hover:bg-emerald-800" if active

    color = variant == :submenu ? 'text-slate-500' : 'text-slate-600'
    "#{shared} #{spacing} font-medium #{color} hover:bg-emerald-50 hover:text-emerald-800"
  end

  def sidebar_section_open?(*controllers)
    controllers.any? { |controller| sidebar_item_active?(controller) }
  end

  def form_state_classes(object, attribute)
    return 'input-field-error border border-rose-500 bg-rose-50' if object.errors[attribute].any?

    'border border-slate-200 bg-slate-50'
  end

  def error_message_for(object, attribute, label: nil, error_id: nil)
    return '' unless object && object.errors[attribute].any?

    model = object.class.name.underscore.tr('/', '_')
    name = label || validation_attribute_name(object, attribute)
    messages = object.errors[attribute].uniq
    error_id ||= "#{model}_#{attribute}_error"

    safe_join(messages.each_with_index.map do |message, index|
      content_tag(:p, "#{name} #{message}",
                  id: index.zero? ? error_id : "#{error_id}_#{index + 1}",
                  role: 'alert', class: 'mt-1 text-xs text-rose-600',
                  data: { server_field_error: true, validation_attribute: attribute })
    end)
  end

  def sort_link(column, title = nil, frame: nil, url_options: {}, effective_direction: nil)
    title ||= column.titleize
    direction = params[:sort] == column && (effective_direction || params[:direction]) != 'asc' ? 'asc' : 'desc'
    indicator = sort_indicator(column, effective_direction:)
    query = request.query_parameters.merge(sort: column, direction: direction, page: nil)
    destination = url_for(query.merge(url_options))

    link_to(safe_join([title, indicator]), destination,
            class: 'inline-flex items-center gap-1 text-xs font-medium text-slate-500 hover:text-slate-800',
            data: frame ? { turbo_frame: frame } : nil)
  end

  def sort_indicator(column, effective_direction: nil)
    active = params[:sort] == column
    css = active ? 'size-3 text-slate-800' : 'size-3 text-slate-300 opacity-50'

    delta_icon(active && (effective_direction || params[:direction]) != 'asc' ? 'arrow-down' : 'arrow-up', class: css)
  end

  def user_status_badge(status)
    classes = case status
              when 'pending' then 'bg-amber-50 text-amber-800'
              when 'active' then 'bg-emerald-50 text-emerald-700'
              when 'suspended' then 'bg-amber-50 text-amber-700'
              when 'blocked' then 'bg-rose-50 text-rose-700'
              else 'bg-slate-100 text-slate-600'
              end
    label = t("admin.users.statuses.#{status}")
    tag.span(label, class: "inline-flex rounded-full px-2.5 py-1 text-xs font-semibold #{classes}")
  end

  def user_avatar(user, size: 'h-9 w-9', online_indicator: false)
    theme = user_avatar_theme(user)
    online_classes = 'absolute -bottom-0.5 -right-0.5 h-3 w-3 rounded-full border-2 border-white bg-emerald-500'
    online_dot = online_indicator && user.online? ? tag.span(class: online_classes) : nil

    tag.div(
      class: "relative inline-flex #{size} items-center justify-center rounded-full text-sm font-semibold",
      style: theme[:style],
      'data-user-id' => user.id
    ) do
      safe_join([
        tag.span(user.initials),
        online_dot
      ].compact)
    end
  end
end

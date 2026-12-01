# frozen_string_literal: true

# Email template catalog pagination and filtering.
module EmailTemplateListing
  SORT_COLUMNS = { 'name' => :name, 'key' => :key, 'locale' => :locale,
                   'status' => :status, 'updated_at' => :updated_at }.freeze

  private

  def load_template_catalog
    visible = policy_scope(EmailTemplate)
    preload_email_template_access
    @categories = visible.distinct.order(:category).pluck(:category).compact_blank
    query = EmailTemplatesQuery.new(visible, params)
    scope = query.call
    @filter_errors = query.date_errors
    prepare_template_pagination(scope)
    @templates = paginated_templates(scope)
    counter_scope = EmailTemplatesQuery.new(visible, params.except(:status), include_archived: true).call
    @counts = counter_scope.group(:status).count
  end

  def preload_email_template_access
    current_user.email_template_policy_snapshot = EmailTemplatePolicy::ListingSnapshot.new(
      active_admin: current_user.active? && current_user.admin?,
      super_admin: current_user.role?('super_admin'),
      permissions: email_template_permissions,
      organization_ids: accessible_email_organization_ids
    )
  end

  def email_template_permissions
    current_user.effective_permission_codes
  end

  def accessible_email_organization_ids
    current_user.organization_memberships.accessible.pluck(:organization_id).to_set
  end

  def clear_email_template_access
    current_user.email_template_policy_snapshot = nil
  end

  def prepare_template_pagination(scope)
    @unfiltered_count = policy_scope(EmailTemplate).count
    @total = scope.count
    @per_page = table_page_size_for('email_templates')
    @total_pages = [(@total.to_f / @per_page).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @total_pages)
  end

  def paginated_templates(scope)
    field = SORT_COLUMNS.fetch(params[:sort].to_s, :updated_at)
    direction = params[:direction] == 'asc' ? :asc : :desc
    template = EmailTemplate.arel_table
    scope.includes(:organization, :published_version)
         .order(template[field].public_send(direction), template[:id].public_send(direction))
         .limit(@per_page).offset((@page - 1) * @per_page)
  end
end

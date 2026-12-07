# frozen_string_literal: true

module SystemRoles
  module Directory
    private

    def load_directory
      load_directory_filters
      load_directory_records
      load_directory_metrics
      @new_system_role = SystemRole.new(status: :inactive, role_type: :system) if policy(SystemRole).create?
    end

    def load_directory_filters
      @archived = params[:filter] == 'archived'
      @role_search = params[:search].to_s.strip.slice(0, 100)
      @role_type = params[:role_type].presence_in(%w[system branch])
      load_directory_sort
      @role_status = params[:status].presence_in(@archived ? %w[deprecated] : %w[active inactive])
    end

    def load_directory_sort
      @role_sort = params[:sort].presence_in(%w[name code recent]) || 'name'
      @role_direction = params[:direction].presence_in(%w[asc desc]) || (@role_sort == 'recent' ? 'desc' : 'asc')
    end

    def load_directory_records
      scope = @archived ? SystemRole.deprecated : SystemRole.available
      @unfiltered_count = scope.count
      @system_roles = paginate_table_listing(sort_directory(filter_directory(scope)), table_key: 'system_roles')
    end

    def load_directory_metrics
      @role_metrics = {
        total: SystemRole.available.count + SystemRole.deprecated.count,
        active: SystemRole.available.active.count,
        protected: SystemRole.available.where(code: SystemRole::ADMINISTRATIVE_CODES).count,
        archived: SystemRole.deprecated.count
      }
    end

    def filter_directory(scope)
      scope = scope.where(role_type: @role_type) if @role_type
      scope = scope.where(status: @role_status) if @role_status
      return scope if @role_search.blank?

      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(@role_search)}%"
      scope.where(
        'system_roles.name ILIKE :pattern OR system_roles.code ILIKE :pattern ' \
        'OR system_roles.description ILIKE :pattern', pattern:
      )
    end

    def sort_directory(scope)
      column = { 'code' => :code, 'recent' => :updated_at }.fetch(@role_sort, :name)
      direction = @role_direction == 'desc' ? :desc : :asc
      scope.order(column => direction, id: direction)
    end
  end
end

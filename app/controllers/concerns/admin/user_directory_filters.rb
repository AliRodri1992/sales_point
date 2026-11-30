# frozen_string_literal: true

module Admin
  # Keeps company-wide and branch-only directory filters in the same scope
  # as UserPolicy::Scope, including filters submitted outside the interface.
  module UserDirectoryFilters
    private

    def load_directory_filters
      access = Users::AdministrationAccess.new(actor: current_user, organization: current_organization)
      @visible_directory_branches = access.branch_ids_for(:index) unless access.company?(:index)
      @filter_roles = SystemRole.active.not_deleted
      @filter_branches = current_organization.branches.not_deleted.where(operational_status: 'active')
      restrict_directory_filters if @visible_directory_branches
      @filter_roles = @filter_roles.order(:role_type, :name)
      @filter_branches = @filter_branches.order(:name)
    end

    def restrict_directory_filters
      assigned = UserRole.active.where(organization: current_organization,
                                       branch_id: @visible_directory_branches).select(:system_role_id)
      @filter_roles = @filter_roles.where(id: assigned)
      @filter_branches = @filter_branches.where(id: @visible_directory_branches)
    end
  end
end

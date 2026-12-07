# frozen_string_literal: true

module Users
  # Separates company-wide user permissions from branch-scoped grants.
  # Other modules can continue using User#permission? without inheriting
  # the Users module's stricter account-management boundaries.
  class AdministrationAccess
    attr_reader :organization

    def initialize(actor:, organization: CurrentOrganizationAccess.organization)
      @actor = actor
      @organization = organization
    end

    def company?(action)
      eligible? && (administrator? || (global_codes.include?('users.access') &&
        global_codes.include?("users.#{action}")))
    end

    # Explicit global grants are mandatory for sensitive account transitions,
    # including administrators that bypass catalog access checks.
    def company_grant?(action)
      eligible? && global_codes.include?("users.#{action}")
    end

    def company_create?
      company?(:create) && (administrator? || company?(:invite))
    end

    def company_any?(actions)
      eligible? && (administrator? || (global_codes.include?('users.access') &&
        actions.any? { |action| global_codes.include?("users.#{action}") }))
    end

    def branch_ids_for(action)
      return [] unless eligible? && organization

      @branch_ids ||= {}
      @branch_ids[action] ||= begin
        ids = branch_ids_with('users.access') & branch_ids_with("users.#{action}")
        action.to_s == 'create' ? ids & branch_ids_with('users.invite') : ids
      end
    end

    def branch_ids_for_any(actions)
      actions.flat_map { |action| branch_ids_for(action) }.uniq
    end

    def branch_account?(account, action)
      return false unless account.is_a?(User) && account.persisted?
      return false if account == @actor || account.admin?

      ids = branch_ids_for(action)
      ids.any? && UserRole.active.exists?(user: account, organization:, branch_id: ids)
    end

    def branch_role_assignable?(branch_id, role_id, action:)
      return true if company_role_assignment?(action)
      return false unless branch_ids_for(action).include?(branch_id)

      role = SystemRole.branch.active.not_deleted.find_by(id: role_id)
      return false unless role && SystemRole::ADMINISTRATIVE_CODES.exclude?(role.code)

      role_codes = role.permissions.where(status: 'active')
                       .where(system_role_permissions: { deleted_at: nil }).pluck(:code)
      (role_codes - branch_permission_codes(branch_id)).empty?
    end

    private

    def company_role_assignment?(action)
      action.to_sym == :create ? company_create? : company?(action)
    end

    def eligible?
      return false unless @actor&.active? && @actor.deleted_at.nil?
      return !CurrentOrganizationAccess.enforce_tenant unless organization

      @actor.organization_memberships.accessible.exists?(organization:)
    end

    def administrator?
      @actor.organization_role?(SystemRole::ADMINISTRATIVE_CODES, organization:)
    end

    def global_codes
      @global_codes ||= permission_scope.where(branch_id: nil).distinct.pluck('permissions.code')
    end

    def branch_permission_codes(branch_id)
      permission_scope.where(branch_id:).distinct.pluck('permissions.code')
    end

    def branch_ids_with(code)
      permission_scope.where.not(branch_id: nil)
                      .where(branch_id: organization.branches.not_deleted
                          .where(operational_status: 'active').select(:id))
                      .where(permissions: { code: }).distinct.pluck(:branch_id)
    end

    def permission_scope
      @permission_scope ||= begin
        assignments = @actor.user_roles.active
        assignments = assignments.where(organization:) if organization
        assignments.joins(system_role: :permissions)
                   .where(system_role_permissions: { deleted_at: nil }, permissions: { status: 'active' })
      end
    end
  end
end

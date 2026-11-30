# frozen_string_literal: true

class UserPolicy < CatalogPolicy
  self.permission_prefix = 'users'

  def index?
    access.company?(:index) || access.branch_ids_for(:index).any?
  end

  def show?(account = record)
    access.company?(:show) || access.branch_account?(account, :show)
  end

  def create?
    return true if access.company?(:create) && (administrator? || access.company?(:invite))

    access.branch_ids_for(:create).any?
  end

  def update?(account = record)
    return false if account.is_a?(User) && administrative_account?(account) && !user.role?('super_admin')
    return editable_account?(account) if access.company?(:update)

    access.branch_account?(account, :update)
  end

  def destroy?(account = record)
    return false unless access.company?(:destroy) && user.permission?('users.destroy')

    manageable_status_target?(account) && account != user
  end

  def manage_status?
    access.company_any?(%w[suspend reactivate block unblock destroy]) &&
      manageable_status_target? && record != user
  end

  def resend_invitation?
    access.company?(:resend_invitation) && user.permission?('users.resend_invitation') && editable_account?
  end

  def branch_only_update?(account = record)
    !access.company?(:update) && access.branch_account?(account, :update)
  end

  def branch_only_create?
    !access.company?(:create) && access.branch_ids_for(:create).any?
  end

  def writable_branch_ids(account = record)
    access.branch_ids_for(account.is_a?(User) && account.persisted? ? :update : :create)
  end

  class Scope < ApplicationPolicy::Scope
    USER_ACTIONS = (GranularPermissionCatalog::ACTIONS - ['access'] +
                    %w[invite resend_invitation suspend reactivate block unblock]).freeze

    def resolve
      return scope.none unless user

      access = Users::AdministrationAccess.new(actor: user)
      return scope.not_deleted if access.company_any?(USER_ACTIONS)

      branches = access.branch_ids_for_any(USER_ACTIONS)
      return scope.none if branches.empty?

      members = UserRole.active.where(organization: access.organization, branch_id: branches).select(:user_id)
      scope.not_deleted.where(id: members)
    end
  end

  private

  def access
    @access ||= Users::AdministrationAccess.new(actor: user)
  end

  def editable_account?(account = record)
    return true unless account.is_a?(User) && account.persisted?
    return false if administrative_account?(account) && !user.role?('super_admin')
    return true if administrator?

    account != user && single_organization?(account)
  end

  def manageable_status_target?(account = record)
    return false unless editable_account?(account)
    return true unless account.is_a?(User) && administrative_account?(account)

    user.role?('super_admin') && !account.role?('super_admin')
  end

  def administrative_account?(account)
    return false unless account.is_a?(User)
    return account.admin? unless account.association(:user_roles).loaded?

    account.user_roles.any? { |assignment| administrative_assignment?(assignment) }
  end

  def administrative_assignment?(assignment)
    role = assignment.system_role
    role && assignment.deleted_at.nil? && role.deleted_at.nil? && role.active? &&
      local_administrative_grant?(assignment) &&
      SystemRole::ADMINISTRATIVE_CODES.include?(role.code)
  end

  def local_administrative_grant?(assignment)
    organization = CurrentOrganizationAccess.organization
    organization.nil? || assignment.organization_id == organization.id
  end

  def single_organization?(account)
    return account.organization_memberships.active.one? unless account.association(:organization_memberships).loaded?

    account.organization_memberships.one? { |membership| membership.active? && membership.deleted_at.nil? }
  end
end

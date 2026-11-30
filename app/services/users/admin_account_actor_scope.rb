# frozen_string_literal: true

module Users
  # Enforces the same limits at the write boundary as the Pundit policy.
  # A forged request cannot mutate company identity or another branch's roles.
  module AdminAccountActorScope
    private

    def validate_actor_scope!
      return true unless @actor

      access = Users::AdministrationAccess.new(actor: @actor, organization: @organization)
      return true if actor_scope_allowed?(access)
      return reject_delegated_employee? if @user.new_record? && @user.employee? && !@actor.admin?

      raise Pundit::NotAuthorizedError
    end

    def reject_delegated_employee?
      @user.errors.add(:user_type, I18n.t('admin.users.ui.delegated_employee_restricted'))
      false
    end

    def actor_scope_allowed?(access)
      return create_scope_allowed?(access) if @user.new_record?
      return company_fields_allowed? if access.company?(:update)

      access.branch_account?(@user, :update) && @attributes.keys.all? { |key| key.to_sym == :branch_role_assignments }
    end

    def create_scope_allowed?(access)
      return company_fields_allowed? if access.company_create?

      branch_create_allowed?(access)
    end

    def company_fields_allowed?
      @actor.admin? || (!@attributes.key?(:system_role_ids) && !@attributes.key?(:branch_role_assignments))
    end

    def branch_create_allowed?(access)
      access.branch_ids_for(:create).any? && !@attributes.key?(:system_role_ids)
    end
  end
end

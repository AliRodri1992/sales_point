# frozen_string_literal: true

module Users
  # Enforces the same limits at the write boundary as the Pundit policy.
  # A forged request cannot mutate company identity or another branch's roles.
  module AdminAccountActorScope
    private

    def validate_actor_scope!
      return unless @actor

      access = Users::AdministrationAccess.new(actor: @actor, organization: @organization)
      return if actor_scope_allowed?(access)

      raise Pundit::NotAuthorizedError
    end

    def actor_scope_allowed?(access)
      operation = @user.new_record? ? :create : :update
      return company_fields_allowed? if access.company?(operation)
      return branch_create_allowed?(access) if @user.new_record?

      access.branch_account?(@user, :update) && @attributes.keys.all? { |key| key.to_sym == :branch_role_assignments }
    end

    def company_fields_allowed?
      @actor.admin? || (!@attributes.key?(:system_role_ids) && !@attributes.key?(:branch_role_assignments))
    end

    def branch_create_allowed?(access)
      access.branch_ids_for(:create).any? && !@attributes.key?(:system_role_ids)
    end
  end
end

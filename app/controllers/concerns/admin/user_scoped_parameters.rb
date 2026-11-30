# frozen_string_literal: true

module Admin
  # Keeps forged identity and global-role attributes out of branch-only writes.
  module UserScopedParameters
    private

    def user_params
      return branch_update_params if @user.persisted? && policy(@user).branch_only_update?
      return branch_create_params if @user.new_record? && policy(User).branch_only_create?

      reject_delegated_role_changes!
      params.expect(user: [:email, :username, :user_type, :theme, :language_id,
                           { system_role_ids: [], branch_role_assignments: [] }])
    end

    def branch_update_params
      fields = params.require(:user)
      raise Pundit::NotAuthorizedError unless fields.keys.all?('branch_role_assignments')

      params.expect(user: [{ branch_role_assignments: [] }])
    end

    def branch_create_params
      raise Pundit::NotAuthorizedError if params[:user]&.key?(:system_role_ids)

      params.expect(user: [:email, :username, :user_type, :theme, :language_id,
                           { branch_role_assignments: [] }])
    end

    def reject_delegated_role_changes!
      return if current_user.admin?

      fields = params[:user] || {}
      raise Pundit::NotAuthorizedError if fields.key?(:system_role_ids) || fields.key?(:branch_role_assignments)
    end
  end
end

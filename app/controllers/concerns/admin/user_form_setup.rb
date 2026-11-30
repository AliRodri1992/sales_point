# frozen_string_literal: true

module Admin
  # Options and persistence wiring shared by new and edit user screens.
  module UserFormSetup
    private

    def account_writer
      Users::AdminAccountWriter.new(
        user: @user, organization: current_organization, attributes: user_params, actor: current_user
      )
    end

    def load_form_options
      @languages = Language.selectable.or(Language.where(id: @user&.language_id)).order(:name)
      @themes = Theme.all
      roles = organization_selectable_roles
      load_system_roles(roles)
      load_branch_roles(roles)
    end

    def load_system_roles(roles)
      @roles = roles.system
      @roles = @roles.where.not(code: SystemRole::ADMINISTRATIVE_CODES) unless current_user.role?('super_admin')
      @roles = @roles.order(:name)
    end

    def load_branch_roles(roles)
      @branches = Users::BranchRoleAssignments.branch_options(user: @user, organization: current_organization)
      @branch_scoped_editor = branch_scoped_form?
      restrict_branch_options if @branch_scoped_editor
      @branch_roles = roles.branch.order(:name)
    end

    def branch_scoped_form?
      return policy(@user).branch_only_update? if @user&.persisted?

      policy(User).branch_only_create?
    end

    def restrict_branch_options
      policy_record = @user&.persisted? ? @user : User
      @branches = @branches.where(id: policy(policy_record).writable_branch_ids)
      @branch_grant_access = Users::AdministrationAccess.new(actor: current_user, organization: current_organization)
    end

    def organization_selectable_roles
      retained_ids = if @user&.persisted?
                       @user.user_roles.where(organization: current_organization).select(:system_role_id)
                     else
                       []
                     end
      SystemRole.available.where(status: 'active').or(SystemRole.available.where(id: retained_ids))
    end
  end
end

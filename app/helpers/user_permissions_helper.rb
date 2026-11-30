# frozen_string_literal: true

module UserPermissionsHelper
  def allowed_user_transitions(user, organization:)
    return [] unless policy(user).manage_status?

    status = user.organization_memberships.active.find_by(organization:)&.account_status
    access = Users::AdministrationAccess.new(actor: current_user, organization:)
    Users::StatusTransition.allowed_targets(user, organization:).select do |target|
      permission = if status == 'blocked' && target != 'deleted'
                     'users.unblock'
                   else
                     Users::StatusTransition::PERMISSIONS.fetch(target)
                   end
      access.company_grant?(permission.delete_prefix('users.'))
    end
  end
end

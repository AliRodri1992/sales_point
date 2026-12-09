# frozen_string_literal: true

module DemoRequests
  # Public leads belong to the platform, not to customer organizations.
  module Access
    def self.organization
      id = ENV['DELTA_POS_DEMO_ORGANIZATION_ID'].presence
      return Organization.active_records.find_by(id:) if id
      return unless Rails.env.development?

      Organization.active_records.find_by(tax_id: 'DPO260101AB1')
    end

    def self.allowed?(user)
      platform = organization
      return false unless platform && user&.employee? && user.active?
      return false unless CurrentOrganizationAccess.organization == platform

      user.organization_role?(SystemRole::ADMINISTRATIVE_CODES, organization: platform)
    end

    def self.assignees
      platform = organization
      return User.none unless platform

      User.active.where(user_type: :employee, id: platform.organization_memberships.accessible.select(:user_id))
          .order(Arel.sql('COALESCE(username, email) ASC'))
    end
  end
end

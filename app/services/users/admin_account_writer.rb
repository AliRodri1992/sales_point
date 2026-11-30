# frozen_string_literal: true

module Users
  # Persists admin-edited accounts without replacing branch-scoped role assignments.
  # User creation, organization membership and global role updates are atomic.
  class AdminAccountWriter
    include AdminAccountTenantGuard
    include AdminAccountFormValidations

    def initialize(user:, organization:, attributes:, actor: nil)
      @user = user
      @organization = organization
      @attributes = attributes
      @actor = actor
    end

    def email_changed?
      @email_changed == true
    end

    def save
      validate_actor_scope!
      @user.assign_attributes(user_attributes)
      prepare_new_account if @user.new_record?
      role_ids = requested_role_ids
      branch_roles = branch_role_editor
      return false unless valid_access_selection?(role_ids, branch_roles)
      return false unless @user.valid? && tenant_safe_update?

      persist!(role_ids, branch_roles)
      Users::SessionRevoker.call(@user) if @access_changed
      true
    rescue ActiveRecord::RecordInvalid, Users::OrganizationCapacity::CapacityExceeded => e
      @user.errors.add(:base, e.message) if @user.errors.empty?
      false
    end

    private

    def validate_actor_scope!
      return unless @actor

      access = Users::AdministrationAccess.new(actor: @actor, organization: @organization)
      operation = @user.new_record? ? :create : :update
      if access.company?(operation)
        return if @actor.admin? || @attributes.keys.exclude?(:system_role_ids) &&
                                   @attributes.keys.exclude?(:branch_role_assignments)
      elsif @user.new_record?
        return if access.branch_ids_for(:create).any? && @attributes.keys.exclude?(:system_role_ids)
      elsif access.branch_account?(@user, :update)
        return if @attributes.keys.all? { |key| key.to_sym == :branch_role_assignments }
      end

      raise Pundit::NotAuthorizedError
    end

    def prepare_new_account
      @user.status = :pending
      @user.password = SecureRandom.urlsafe_base64(36)
      @user.password_confirmation = @user.password
      return if @user.language_id.present?

      @user.language = Language.selectable.find_by(code: I18n.locale.to_s) ||
                       Language.selectable.find_by(code: 'es')
    end

    def user_attributes
      @attributes.except(:system_role_ids, :branch_role_assignments, :status, :password, :password_confirmation)
    end

    def requested_role_ids
      values = @attributes[:system_role_ids]
      return nil if values.nil?

      provided = Array(values).compact_blank
      return :invalid unless provided.all? { |value| value.to_s.match?(/\A\d+\z/) }

      ids = provided.map(&:to_i).uniq
      allowed = SystemRole.selectable_for(@user).system.where(id: ids).pluck(:id)
      return :invalid unless ids.sort == allowed.sort
      return :invalid unless permitted_administrative_roles?(ids)

      ids
    end

    def permitted_administrative_roles?(ids)
      return true if @actor&.role?('super_admin')

      protected = SystemRole.system.where(code: SystemRole::ADMINISTRATIVE_CODES).pluck(:id)
      current = @user.user_roles.where(deleted_at: nil, branch_id: nil, organization: @organization,
                                       system_role_id: protected)
                     .pluck(:system_role_id)
      (ids & protected).sort == current.sort
    end

    def branch_role_editor
      Users::BranchRoleAssignments.new(
        user: @user, organization: @organization, actor: @actor, tokens: @attributes[:branch_role_assignments]
      )
    end

    def persist!(role_ids, branch_roles)
      @organization.with_lock do
        Users::OrganizationCapacity.new(organization: @organization).ensure_available! if @user.new_record?
        persist_account!(role_ids, branch_roles)
      end
    end

    def persist_account!(role_ids, branch_roles)
      User.transaction do
        created = @user.new_record?
        @user.save!
        raise ActiveRecord::RecordInvalid, @user unless last_admin_role_safe?(role_ids)

        previous_access = active_assignment_pairs
        handle_account_membership(created)
        sync_system_roles!(role_ids) unless role_ids.nil?
        branch_roles.apply!
        revoke_changed_access!(created, previous_access)
      end
    end

    def handle_account_membership(created)
      @email_changed = !created && @user.saved_change_to_email? && @user.pending?
      UserInvitation.revoke_for!(@user) if @email_changed
      return unless created

      @user.organization_memberships.create!(
        organization: @organization, status: :active, account_status: :pending
      )
    end

    def revoke_changed_access!(created, previous_access)
      @access_changed = !created && previous_access != active_assignment_pairs
      @user.update!(session_revoked_at: Time.current) if @access_changed
    end

    def active_assignment_pairs
      pairs = @user.user_roles.active.where(organization: @organization).pluck(:system_role_id, :branch_id)
      pairs.sort_by { |id, branch| [id, branch || 0] }
    end

    def sync_system_roles!(role_ids)
      assignments = @user.user_roles.joins(:system_role)
      assignments = assignments.where(branch_id: nil, deleted_at: nil, organization: @organization)
                               .where(system_roles: { role_type: 'system' })
      current_ids = assignments.pluck(:system_role_id)
      assignments.where.not(system_role_id: role_ids).find_each do |assignment|
        assignment.update!(deleted_at: Time.current)
        record_role_change!(assignment, 'revoked')
      end
      (role_ids - current_ids).each do |id|
        assignment = @user.user_roles.create!(system_role_id: id, organization: @organization)
        record_role_change!(assignment, 'granted')
      end
    end

    def record_role_change!(assignment, action)
      UserRoleAuditEvent.record!(
        user: @user, organization: @organization, actor: @actor, assignment:, action:
      )
    end
  end
end

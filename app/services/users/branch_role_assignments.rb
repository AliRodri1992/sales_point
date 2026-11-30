# frozen_string_literal: true

module Users
  # Applies branch role selections only within the current organization.
  class BranchRoleAssignments
    def self.branch_options(user:, organization:)
      return Branch.none unless organization

      scope = organization.branches.with_deleted
      retained_ids = user&.persisted? ? user.user_roles.where(deleted_at: nil).select(:branch_id) : []
      scope.where(operational_status: 'active', deleted_at: nil).or(scope.where(id: retained_ids)).order(:name)
    end

    def initialize(user:, organization:, tokens:, actor: nil)
      @user = user
      @organization = organization
      @tokens = tokens
      @actor = actor
      @operation = user.new_record? ? :create : :update
    end

    def valid?
      return true if @tokens.nil?

      parsed = parse_tokens
      parsed && valid_branch_ids?(parsed) && valid_role_ids?(parsed)
    end

    def selected_pairs
      return local_assignments.pluck(:branch_id, :system_role_id) if @tokens.nil?

      parse_tokens || []
    end

    def validation_pairs
      return selected_pairs unless restricted?

      retained = @user.user_roles.joins(:system_role).where(deleted_at: nil, organization: @organization)
                      .where.not(branch_id: managed_branch_ids)
                      .where(system_roles: { role_type: 'branch' })
                      .pluck(:branch_id, :system_role_id)
      (selected_pairs + retained).uniq
    end

    def apply!
      return if @tokens.nil?

      desired = parse_tokens
      existing = local_assignments.to_a
      revoke_missing!(existing, desired)
      create_missing!(existing, desired)
    end

    private

    def valid_branch_ids?(parsed)
      ids = parsed.map(&:first).uniq
      allowed = @organization.branches.not_deleted.where(operational_status: 'active', id: ids).pluck(:id)
      existing = local_assignments.pluck(:branch_id, :system_role_id)
      parsed.all? do |pair|
        (allowed.include?(pair.first) || existing.include?(pair)) &&
          (!restricted? || managed_branch_ids.include?(pair.first))
      end
    end

    def valid_role_ids?(parsed)
      ids = parsed.map(&:last).uniq
      allowed = SystemRole.branch.active.not_deleted.where(id: ids).pluck(:id)
      existing = local_assignments.pluck(:branch_id, :system_role_id)
      parsed.all? { |pair| existing.include?(pair) || assignable_role_pair?(pair, allowed) }
    end

    def assignable_role_pair?(pair, allowed)
      allowed.include?(pair.last) &&
        (!restricted? || access.branch_role_assignable?(pair.first, pair.last, action: operation))
    end

    def local_assignments
      assignments = @user.user_roles.joins(:system_role).where(deleted_at: nil)
                         .where(branch_id: @organization.branches.with_deleted.select(:id))
                         .where(system_roles: { role_type: 'branch' })
      restricted? ? assignments.where(branch_id: managed_branch_ids) : assignments
    end

    def revoke_missing!(existing, desired)
      existing.each do |assignment|
        next if desired.include?([assignment.branch_id, assignment.system_role_id])

        assignment.update!(deleted_at: Time.current)
        audit_assignment!(assignment, 'revoked')
      end
    end

    def create_missing!(existing, desired)
      active_pairs = existing.map { |assignment| [assignment.branch_id, assignment.system_role_id] }
      (desired - active_pairs).each do |branch_id, role_id|
        assignment = @user.user_roles.create!(branch_id:, system_role_id: role_id)
        audit_assignment!(assignment, 'granted')
      end
    end

    def audit_assignment!(assignment, action)
      UserRoleAuditEvent.record!(
        user: @user, organization: @organization, actor: @actor, assignment:, action:
      )
    end

    # Keep assignments in other branches untouched even when the request contains
    # a forged token. Controller authorization does not replace this write guard.
    def restricted?
      @actor && !access.company?(operation)
    end

    attr_reader :operation

    def managed_branch_ids
      access.branch_ids_for(operation)
    end

    def access
      @access ||= Users::AdministrationAccess.new(actor: @actor, organization: @organization)
    end

    def parse_tokens
      values = Array(@tokens).compact_blank.uniq
      return [] if values.empty?
      return unless values.all? { |value| value.to_s.match?(/\A\d+:\d+\z/) }

      values.map { |value| value.split(':').map(&:to_i) }
    end
  end
end

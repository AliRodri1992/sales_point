# frozen_string_literal: true

module Admin
  # Applies the user-directory sort order, including organization-local status.
  module UserListingSorting
    private

    def effective_user_sort_column
      self.class::SORTABLE_COLUMNS.include?(params[:sort]) ? params[:sort] : 'users.email'
    end

    def effective_user_sort_direction
      self.class::SORT_DIRECTIONS.include?(params[:direction]) ? params[:direction] : 'asc'
    end

    def expose_effective_user_sort
      @effective_users_sort_column = effective_user_sort_column
      @effective_users_sort_direction = effective_user_sort_direction
    end

    def apply_sorting(scope)
      column = effective_user_sort_column
      direction = effective_user_sort_direction
      return scope.order(column => direction) unless column == 'users.status'

      order_by_membership_status(scope, direction)
    end

    def order_by_membership_status(scope, direction)
      scope.joins(:organization_memberships)
           .where(organization_memberships: { organization_id: current_organization.id,
                                              status: 'active', deleted_at: nil })
           .order(Arel.sql("organization_memberships.account_status #{direction.upcase}"))
           .order('users.id': :asc)
    end
  end
end

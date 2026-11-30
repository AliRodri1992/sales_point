# frozen_string_literal: true

module Admin
  class UserRestorationsController < ApplicationController
    layout 'admin_dashboard'
    before_action :authenticate_user!
    before_action { head :forbidden unless current_organization }
    before_action :verify_restore_permission!

    def index
      load_deleted_users
    end

    def create
      user = restore_target
      @restoration_form = restoration_service(user)
      return render_invalid_restoration(user) unless @restoration_form.call

      message = if queue_pending_invitation(user)
                  t('admin.users.status_management.restored')
                else
                  t('admin.users.ui.restored_needs_roles')
                end
      redirect_to admin_user_path(user), notice: message
    rescue Users::InvitationDispatcher::DeliveryError
      redirect_to admin_user_path(user), alert: t('admin.users.status_management.invitation_delivery_failed')
    rescue ArgumentError, Users::OrganizationCapacity::CapacityExceeded => e
      redirect_to admin_user_restorations_path, alert: e.message
    end

    private

    def restore_target
      members = current_organization.organization_memberships.active
                                    .where(account_status: 'deleted').select(:user_id)
      User.with_deleted.where(id: members).find(params[:user_id])
    end

    def restoration_service(user)
      Users::AccountRestoration.new(
        user:, actor: current_user, organization: current_organization, reason: params[:reason]
      )
    end

    def load_deleted_users
      @unfiltered_count = deleted_users_scope.count
      scope = filtered_deleted_users
      @total_count = scope.count
      @deleted_users = paginate_deleted_users(scope)
    end

    def deleted_users_scope
      members = current_organization.organization_memberships.active
                                    .where(account_status: 'deleted').select(:user_id)
      User.with_deleted.where(id: members)
    end

    def filtered_deleted_users
      scope = deleted_users_scope
      query = params[:q].to_s.strip
      return scope if query.blank?

      scope.where('users.email ILIKE :q OR users.username ILIKE :q', q: "%#{ActiveRecord::Base.sanitize_sql_like(query)}%")
    end

    def paginate_deleted_users(scope)
      @per_page = 20
      @total_pages = [(@total_count / @per_page.to_f).ceil, 1].max
      @current_page = params[:page].to_i.clamp(1, @total_pages)
      scope.order(created_at: :desc, id: :desc)
           .limit(@per_page).offset((@current_page - 1) * @per_page)
    end

    def queue_pending_invitation(user)
      return unless user.pending?
      return unless Users::InvitationEligibility.ready?(user:, organization: current_organization)

      Users::InvitationDispatcher.call(user:, organization: current_organization)
    end

    def render_invalid_restoration(user)
      @restoration_error_target_id = user.id
      load_deleted_users
      render :index, status: :unprocessable_content
    end

    def verify_restore_permission!
      authorize User, :index?
      authorized = current_user.role?('super_admin') && current_user.permission?('users.restore')
      raise Pundit::NotAuthorizedError unless authorized
    end
  end
end

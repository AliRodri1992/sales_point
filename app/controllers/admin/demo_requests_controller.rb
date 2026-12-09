# frozen_string_literal: true

module Admin
  class DemoRequestsController < ApplicationController
    layout 'admin_dashboard'
    before_action :authenticate_user!
    before_action :authorize_directory
    before_action :set_demo_request, only: %i[show update]

    PER_PAGE = 10
    PER_PAGE_OPTIONS = TablePagePreference::OPTIONS
    ACTIVITY_PAGE_SIZE = 10
    DIRECTORY_KEYS = %w[search status follow_up contact_outcome demo_outcome sort direction per_page page].freeze

    def index
      setup_filters_and_queries
      setup_pagination
    end

    def show
      authorize @demo_request
      setup_detail
    end

    def update
      authorize @demo_request
      delivery_plan = persist_workflow
      return handle_failed_update unless delivery_plan

      delivery_plan.enqueue
      redirect_to admin_demo_request_path(@demo_request, directory_parameters),
                  notice: t('admin.demo_requests.updated'), status: :see_other
    end

    private

    def authorize_directory
      authorize DemoRequest, :index?
    end

    def persist_workflow
      @demo_request.with_lock do
        workflow = DemoRequests::Workflow.new(@demo_request, current_user, @demo_request.status,
                                              @demo_request.assigned_to_id)
        delivery_plan = DemoRequests::DeliveryPlan.new(@demo_request, current_user)
        next unless save_workflow_changes

        delivery_plan.record
        workflow.record
        delivery_plan
      end
    end

    def save_workflow_changes
      @demo_request.assign_attributes(demo_request_params)
      @demo_request.note_author = current_user
      valid_assignee_selection? && @demo_request.save
    end

    def valid_assignee_selection?
      return true unless @demo_request.will_save_change_to_assigned_to_id?
      return true if @demo_request.assigned_to_id.blank?
      return true if DemoRequests::Access.assignees.exists?(@demo_request.assigned_to_id)

      @demo_request.errors.add(:assigned_to_id, :invalid)
      false
    end

    def setup_filters_and_queries
      @filters = DemoRequests::Filters.new(params, current_user, per_page: table_page_size_for('demo_requests'))
      @demo_requests = @filters.call
      @metrics = @filters.metrics
    end

    def setup_pagination
      @per_page = table_page_size_for('demo_requests')
      @total_count = @demo_requests.except(:limit, :offset).count
      @total_pages = [(@total_count / @per_page.to_f).ceil, 1].max
      @current_page = params[:page].to_i.clamp(1, @total_pages)
    end

    def setup_detail
      @users = DemoRequests::Access.assignees
      setup_activity_pagination
      @directory_parameters = directory_parameters
    end

    def setup_activity_pagination
      scope = @demo_request.activities.visible_history.includes(:user).order(created_at: :desc, id: :desc)
      @activity_pages = [(scope.count / ACTIVITY_PAGE_SIZE.to_f).ceil, 1].max
      @activity_page = params[:activity_page].to_i.clamp(1, @activity_pages)
      @activities = scope.limit(ACTIVITY_PAGE_SIZE).offset((@activity_page - 1) * ACTIVITY_PAGE_SIZE)
    end

    def directory_parameters
      params.permit(*DIRECTORY_KEYS).to_h
    end

    def handle_failed_update
      setup_detail
      render :show, status: :unprocessable_content
    end

    def set_demo_request
      @demo_request = policy_scope(DemoRequest).find(params[:id])
    end

    def demo_request_params
      params.expect(
        demo_request: %i[
          status assigned_to_id scheduled_at note contacted_at contact_channel contact_outcome
          next_follow_up_at next_action demo_outcome
        ]
      )
    end
  end
end

module Admin
  class IncidentsController < ApplicationController
    include TableListingPagination

    REPORT_FIELDS = %i[description expected_result category frequency blocks_operation affected_module affected_screen
                       operation_reference occurred_at].freeze

    layout 'admin_dashboard'
    before_action :authenticate_user!
    before_action { head :forbidden unless current_organization }
    before_action :load_incident, only: %i[show update attachment]

    def index
      @can_manage = policy(tenant.new).manage?
      @team = @can_manage && params[:view] == 'team'
      load_page
    end

    def show
      authorize @incident
    end

    def attachment
      authorize @incident, :show?
      file = @incident.attachments.find(params[:attachment_id])
      send_data file.download, filename: file.filename.to_s, disposition: :attachment, type: file.content_type
    end

    def new
      @incident = build_incident
      authorize @incident
      @incident.submission_key = SecureRandom.uuid
      mod, screen = @incident.origin_screen.to_s.split('#', 2)
      return unless Incident::SCREENS.key?(mod)

      @incident.affected_module = mod
      @incident.affected_screen = screen if Incident::SCREENS.fetch(mod).include?(screen)
    end

    def create
      @incident = build_incident
      authorize @incident
      @incident.submission_key = submission_key
      existing = previous_submission
      return registration_response(existing) if existing

      persist_registration
    rescue ActiveRecord::RecordNotUnique
      raise unless @incident.submission_key

      registration_response(tenant.find_by!(reporter: current_user, submission_key: @incident.submission_key))
    end

    def update
      authorize @incident, :manage?
      changes = params.expect(incident: %i[status priority resolution])
      @incident.record_followup!(current_user, changes)
      redirect_to admin_incident_path(@incident)
    rescue ActiveRecord::RecordInvalid
      render :show, status: :unprocessable_content
    end

    private

    def load_page
      scope = @team ? tenant : tenant.where(reporter: current_user)
      @unfiltered_count = scope.count
      @incident_categories = scope.where.not(category: [nil, '']).distinct.pluck(:category).sort
      @incidents = paginate_table_listing(ordered_incidents(filter_incidents(scope)).includes(:reporter),
                                          table_key: 'incidents')
    end

    def ordered_incidents(scope)
      column = params[:sort].presence_in(%w[folio created_at status priority]) || 'created_at'
      direction = params[:direction] == 'asc' ? :asc : :desc
      scope.order(column => direction, id: :desc)
    end

    def filter_incidents(scope)
      scope = search_incidents(scope)
      scope = scope.where(status: params[:status]) if %w[reported reviewing resolved].include?(params[:status])
      scope = scope.where(category: params[:category]) if @incident_categories.include?(params[:category])
      scope = scope.where(affected_module: params[:affected_module]) if Incident::SCREENS.key?(params[:affected_module])
      case params[:impact]
      when 'yes' then scope.where(blocks_operation: true)
      when 'no' then scope.where(blocks_operation: false)
      when 'unknown' then scope.where(blocks_operation: nil)
      else scope
      end
    end

    def search_incidents(scope)
      term = params[:search].to_s.strip.first(100)
      return scope if term.blank?

      pattern = "%#{Incident.sanitize_sql_like(term)}%"
      scope.where('folio ILIKE :q OR description ILIKE :q', q: pattern)
    end

    def persist_registration
      @incident.assign_attributes(params.expect(incident: REPORT_FIELDS))
      attach_uploads
      return invalid_registration unless @incident.save

      enqueue_sync
      registration_response(@incident)
    end

    def registration_response(record)
      respond_to do |format|
        format.html { redirect_to admin_incident_path(record), notice: t('incidents.created') }
        format.json do
          # The browser navigates to the detail after receiving this JSON response.
          flash.now[:notice] = t('incidents.created')
          flash.keep(:notice)
          render json: { url: admin_incident_path(record) }, status: :created
        end
      end
    end

    def enqueue_sync
      IncidentGithubJob.perform_later(@incident.id) if Incidents::Github.configured?
    rescue RedisClient::Error, ActiveJob::EnqueueError => e
      Rails.logger.warn("Incident #{@incident.folio}: enqueue failed (#{e.class})")
    end

    def tenant
      Incident.where(organization: current_organization)
    end

    def load_incident
      @incident = tenant.find_by!(folio: params[:id])
    end

    def attach_uploads
      uploads = Array(params.dig(:incident, :attachments)).grep(ActionDispatch::Http::UploadedFile)
      @incident.attachments.attach(uploads) if uploads.any?
    end

    def submission_key
      key = params.dig(:incident, :submission_key).to_s
      key if key.match?(/\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/i)
    end

    def previous_submission
      tenant.find_by(reporter: current_user, submission_key: @incident.submission_key) if @incident.submission_key
    end

    def invalid_registration
      respond_to do |format|
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: { errors: @incident.errors.full_messages }, status: :unprocessable_content }
      end
    end

    def origin_context
      token = Rails.application.message_verifier(:incident_origin).verified(params[:origin].to_s)
      context = token&.with_indifferent_access || {}
      return {} unless context[:user_id] == current_user.id && context[:organization_id] == current_organization.id

      context
    end

    def build_incident
      context = origin_context
      tenant.new(reporter: current_user, branch: current_branch, reporter_role: current_user.display_role_name,
                 origin_screen: context[:screen], origin_path: context[:path], request_reference: context[:request_id],
                 app_version: ENV['RELEASE_SHA'].presence)
    end
  end
end

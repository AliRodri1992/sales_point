# frozen_string_literal: true

module Admin
  module IncidentListing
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
      scope = filter_incident_classification(scope)
      filter_incident_impact(scope)
    end

    def filter_incident_classification(scope)
      status = params[:status]
      category = params[:category]
      affected_module = params[:affected_module]
      scope = scope.where(status:) if %w[reported reviewing resolved].include?(status)
      scope = scope.where(category:) if @incident_categories.include?(category)
      scope = scope.where(affected_module:) if Incident::SCREENS.key?(affected_module)
      scope
    end

    def filter_incident_impact(scope)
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
  end
end

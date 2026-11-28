# frozen_string_literal: true

module Admin
  module LanguagesListing
    private

    def load_languages
      scope = Language.not_deleted
      @language_metrics = language_metrics(scope)
      @unfiltered_count = @language_metrics.fetch(:total)
      @languages = filter_scope(scope)
      @total_count = @languages.count
      @languages = apply_sorting(@languages)
      @languages = paginate(@languages)
      @page_clamped = params[:page].present? && params[:page].to_i != @current_page
    end

    def language_metrics(scope)
      counts = scope.group(:status).count
      {
        total: counts.values.sum,
        active: counts.fetch('active', 0),
        inactive: counts.fetch('inactive', 0),
        default: scope.where(code: I18n.default_locale.to_s).count
      }
    end

    def filter_scope(scope)
      scope = search_scope(scope)
      scope = scope.where(status: params[:status]) if Language.statuses.key?(params[:status])

      code = params[:code].to_s.strip.downcase
      scope = scope.where(code:) if code.present?

      default_locale_scope(scope)
    end

    def search_scope(scope)
      term = params[:search].to_s.strip[0, 100]
      return scope if term.blank?

      scope.where('name ILIKE :q OR code ILIKE :q', q: "%#{Language.sanitize_sql_like(term)}%")
    end

    def default_locale_scope(scope)
      case params[:default_only]
      when 'yes' then scope.where(code: I18n.default_locale.to_s)
      when 'no' then scope.where.not(code: I18n.default_locale.to_s)
      else scope
      end
    end

    def apply_sorting(scope)
      sort_column = Admin::LanguagesController::SORTABLE_COLUMNS.include?(params[:sort]) ? params[:sort] : 'name'
      sort_direction = %w[asc desc].include?(params[:direction]) ? params[:direction] : 'asc'

      scope.order(sort_column => sort_direction, id: :asc)
    end

    def paginate(scope)
      page = [params[:page].to_s.to_i, 1].max
      per_page = per_page_param
      @per_page = per_page

      @total_pages = (scope.count / per_page.to_f).ceil
      @total_pages = 1 if @total_pages < 1
      page = @total_pages if page > @total_pages

      @current_page = page
      scope.limit(per_page).offset((page - 1) * per_page)
    end

    def per_page_param
      table_page_size_for('languages')
    end
  end
end

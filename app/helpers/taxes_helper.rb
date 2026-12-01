# frozen_string_literal: true

module TaxesHelper
  def tax_text(key, **)
    t("admin.taxes.#{key}", **)
  end

  def tax_options(key)
    values = case key.to_s
             when 'status', 'price_included' then %w[true false]
             when 'tax_type' then Tax.tax_types.keys
             when 'factor_type' then Tax.factor_types.keys
             when 'validity' then %w[current upcoming ended]
             else []
             end
    values.map { |value| [tax_text("options.#{key}.#{value}"), value] }
  end

  def tax_country_options
    Country.active.order(:name).map { |country| [country.localized_name, country.id] }
  end

  def tax_editor_country_options(selected_country)
    countries = Country.active
    countries = countries.or(Country.where(id: selected_country.id)) if selected_country
    countries.order(:name).map do |country|
      flag = { country_code: country.iso_alpha2, flag_url: country_flag_asset_path(country) }
      [country.localized_name, country.id, { data: flag }]
    end
  end

  def tax_filter_display(key, value)
    choices = key == :country_id ? tax_country_options : tax_options(key)
    choices.find { |_, code| code.to_s == value.to_s }&.first || value
  end

  def tax_rate_label(record)
    return tax_text('options.factor_type.exempt') if record.factor_type_exempt?
    if record.factor_type_rate?
      return number_to_percentage(record.rate.to_d * 100, precision: 6,
                                                          strip_insignificant_zeros: true)
    end

    number_with_precision(record.rate, precision: 6, strip_insignificant_zeros: true)
  end
end

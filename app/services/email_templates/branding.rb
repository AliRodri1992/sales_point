# frozen_string_literal: true

module EmailTemplates
  class Branding
    PLATFORM_LOGO_WEB = 'delta-pos-email-logo.svg'
    PLATFORM_LOGO_EMAIL = 'delta-pos-email-logo.png'
    PLATFORM_LOGO_CID = 'cid:delta-pos-email-logo@delta-pos'
    SVG_PLACEHOLDER = 'DELTA_POS_TRUSTED_EMAIL_LOGO_SVG'
    EMAIL_LOGO_IMAGE = %r{<img\b[^>]*\bsrc=(["'])https?://[^"']*/delta-pos-email-logo[^"']*\.png\1[^>]*>}i

    # Preserve the official SVG geometry and text in previews and saved templates.
    # Only the exact server-owned image is restored after email HTML sanitization.
    def self.platform_logo_svg
      @platform_logo_svg ||= begin
        svg = Rails.root.join('app/assets/images', PLATFORM_LOGO_WEB).read
        svg = svg.sub('<svg ', '<svg data-delta-pos-email-logo="true" ')
        svg.sub('width="372" height="94"',
                'width="320" height="81" style="display:block;width:320px;max-width:100%;height:auto"')
      end
    end

    def self.with_inline_logo(html)
      html.to_s.gsub(EMAIL_LOGO_IMAGE, platform_logo_svg)
    end

    # Clients that strip SVG get the bundled PNG through a MIME Content-ID.
    # This does not depend on a public web server or a localhost tunnel.
    def self.for_delivery(html)
      html.to_s.gsub(platform_logo_svg, email_logo_img).gsub(EMAIL_LOGO_IMAGE, email_logo_img)
    end

    def self.email_logo_img
      <<~HTML.squish
        <img src="#{PLATFORM_LOGO_CID}" width="320" height="81" alt="Delta POS"
             style="display:block;width:320px;max-width:100%;height:auto;border:0;text-decoration:none;">
      HTML
    end

    def self.values(organization: nil)
      global = EmailBrandingSetting.find_by(organization_id: nil)
      local = EmailBrandingSetting.find_by(organization:) if organization
      {
        platform_name: global&.display_name.presence || 'Delta POS',
        organization_name: organization_name(local, organization),
        **contact_values(local, global),
        **color_and_footer_values(local, global),
        platform_logo: platform_logo_url,
        organization_logo: asset_logo(local&.logo&.attached? ? local : global),
        logo_url: platform_logo_url
      }
    end

    def self.contact_values(local, global)
      {
        support_email: setting_value(local, global, :support_email,
                                     ENV.fetch('DELTA_POS_SUPPORT_EMAIL', 'support@example.org')),
        support_url: setting_value(local, global, :support_url,
                                   ENV.fetch('DELTA_POS_SUPPORT_URL', 'https://example.org/support')),
        privacy_url: setting_value(local, global, :privacy_url,
                                   ENV.fetch('DELTA_POS_PRIVACY_URL', 'https://example.org/privacy'))
      }
    end

    def self.color_and_footer_values(local, global)
      {
        primary_color: setting_value(local, global, :primary_color, '#064e3b'),
        secondary_color: setting_value(local, global, :secondary_color, '#047857'),
        button_color: setting_value(local, global, :button_color, '#047857'),
        footer_text: setting_value(local, global, :footer_text, '')
      }
    end

    def self.asset_logo(setting)
      return platform_logo_url unless setting&.logo&.attached?

      mailer_options = Rails.application.config.action_mailer.default_url_options || {}
      Rails.application.routes.url_helpers.rails_blob_url(
        setting.logo, host: configured_host, port: mailer_options[:port],
                      protocol: Rails.env.development? ? 'http' : 'https'
      )
    end

    def self.platform_logo_url
      asset_host = Rails.application.config.action_mailer.asset_host if Rails.env.development?
      asset_host ||= "https://#{configured_host}"
      ActionController::Base.helpers.image_url(PLATFORM_LOGO_EMAIL, host: asset_host)
    end

    def self.configured_host
      host = ENV['DELTA_POS_PUBLIC_HOST'].presence ||
             Rails.application.config.action_mailer.default_url_options&.dig(:host)
      host ||= 'www.example.com' unless Rails.env.production?
      if Rails.env.production? && (host.blank? || placeholder_host?(host))
        raise ArgumentError, 'DELTA_POS_PUBLIC_HOST must be a real public domain'
      end

      host
    end

    def self.placeholder_host?(host)
      host.to_s.match?(/\A(?:[a-z0-9-]+\.)*example\.(?:com|org|net)\z/i)
    end

    def self.organization_name(local, organization)
      local&.display_name.presence || organization&.name || 'Delta POS'
    end

    def self.setting_value(local, global, key, default)
      local&.public_send(key).presence || global&.public_send(key).presence || default
    end
  end
end

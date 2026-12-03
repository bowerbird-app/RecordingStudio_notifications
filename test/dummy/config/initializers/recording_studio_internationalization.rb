# frozen_string_literal: true

RecordingStudioInternationalization.configure do |config|
  config.available_locales = {
    en: { name: "English" },
    fr: { name: "Français" },
    xx: { name: "Test" }
  }
  config.default_locale = :en
end

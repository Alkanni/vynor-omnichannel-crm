module AccountAutoResolveSchedule
  extend ActiveSupport::Concern

  AUTO_RESOLVE_TIME_FORMAT = /\A([01]\d|2[0-3]):[0-5]\d\z/

  included do
    # auto_resolve_last_completed_on is written only by Conversations::ResolutionJob.
    store_accessor :settings, :auto_resolve_mode, :auto_resolve_time, :auto_resolve_timezone, :auto_resolve_last_completed_on

    validates :auto_resolve_time, :auto_resolve_timezone, presence: true, if: :auto_resolve_daily?
    validates :auto_resolve_time, allow_blank: true,
                                  format: { with: AUTO_RESOLVE_TIME_FORMAT,
                                            message: ->(*) { I18n.t('errors.account.auto_resolve_time.invalid') } }
    validate :validate_auto_resolve_timezone
  end

  # Accounts without auto_resolve_mode keep the inactivity mode.
  def auto_resolve_daily?
    auto_resolve_mode == 'daily'
  end

  private

  def validate_auto_resolve_timezone
    return if auto_resolve_timezone.blank? || ActiveSupport::TimeZone[auto_resolve_timezone.to_s].present?

    errors.add(:auto_resolve_timezone, I18n.t('errors.account.auto_resolve_timezone.invalid'))
  end
end

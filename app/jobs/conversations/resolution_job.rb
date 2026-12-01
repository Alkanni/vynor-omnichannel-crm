class Conversations::ResolutionJob < ApplicationJob
  queue_as :low

  def perform(account:)
    return resolve_daily(account) if account.auto_resolve_daily?

    # limiting the number of conversations to be resolved to avoid any performance issues
    resolvable_conversations = conversation_scope(account).limit(Limits::BULK_ACTIONS_LIMIT)
    resolvable_conversations.each do |conversation|
      resolve(account, conversation)
    end
  end

  private

  # Runs once per local date, on the first tick at or after the scheduled time, against a fixed cutoff
  # (scheduled time - auto_resolve_after). Resolved conversations drop out of the scope, so the next tick
  # of the same date retries whatever is left. The date is marked complete only after an empty sweep.
  # A date that has passed is never resumed.
  def resolve_daily(account)
    now = Time.current.in_time_zone(account.auto_resolve_timezone)
    hour, minute = account.auto_resolve_time.split(':').map(&:to_i)
    scheduled_at = now.change(hour: hour, min: minute)
    return if now < scheduled_at || account.auto_resolve_last_completed_on == now.to_date.iso8601

    scope = daily_scope(account, scheduled_at - account.auto_resolve_after.minutes)
    scope.find_each do |conversation|
      # A new message or an overlapping run may have changed the conversation since its batch was read.
      conversation.with_lock { resolve(account, conversation) if scope.exists?(conversation.id) }
    end
    return if scope.exists?

    account.with_lock { account.update!(auto_resolve_last_completed_on: now.to_date.iso8601) }
  end

  def daily_scope(account, cutoff)
    scope = account.conversations.open.where(last_activity_at: ...cutoff).where.not(contact_id: nil)
    account.auto_resolve_ignore_waiting ? scope.where(waiting_since: nil) : scope
  end

  def resolve(account, conversation)
    # send message from bot that conversation has been resolved
    # do this is account.auto_resolve_message is set
    ::MessageTemplates::Template::AutoResolve.new(conversation: conversation).perform if account.auto_resolve_message.present?
    conversation.add_labels(account.auto_resolve_label) if account.auto_resolve_label.present?
    conversation.toggle_status
  end

  def conversation_scope(account)
    base_scope = if account.auto_resolve_ignore_waiting
                   account.conversations.resolvable_not_waiting(account.auto_resolve_after)
                 else
                   account.conversations.resolvable_all(account.auto_resolve_after)
                 end
    # Exclude orphan conversations where contact was deleted but conversation cleanup is pending
    base_scope.where.not(contact_id: nil)
  end
end

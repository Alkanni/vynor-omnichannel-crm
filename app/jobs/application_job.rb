class ApplicationJob < ActiveJob::Base
  # https://api.rubyonrails.org/v5.2.1/classes/ActiveJob/Exceptions/ClassMethods.html
  # The arguments stay out of the log for the same reason as config.active_job.log_arguments.
  discard_on ActiveJob::DeserializationError do |job, error|
    Rails.logger.info("Skipping #{job.class} (Job ID: #{job.job_id}) because of ActiveJob::DeserializationError (#{error.message})")
  end
end

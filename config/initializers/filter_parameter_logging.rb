# Be sure to restart your server when you modify this file.

# Configure sensitive parameters which will be filtered from the log file.
Rails.application.config.filter_parameters += [
  :password, :secret, :_key, :auth, :crypt, :salt, :certificate, :otp, :access, :private, :protected, :ssn,
  :otp_secret, :otp_code, :backup_code, :mfa_token, :otp_backup_codes
]

# Regex to filter all occurrences of 'token' in keys except for 'website_token'
filter_regex = /\A(?!.*\bwebsite_token\b).*token/i

# Apply the regex for filtering
Rails.application.config.filter_parameters += [filter_regex]

# Customer message and contact fields from webhook payloads, widget and dashboard requests. Anchored to whole keys,
# because a plain symbol also matches keys that only contain the word (:text would hide context, :name inbox_name).
Rails.application.config.filter_parameters += [
  /\A(?:content|text|body|caption|email|phone_number|name|first_name|last_name|username|wa_id|from|recipient_id)\z/i
]

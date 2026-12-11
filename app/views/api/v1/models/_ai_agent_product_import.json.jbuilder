# A product import (see AiAgent::ProductImport), with its rows and groups when details is given. A row has its number in
# the file, its values, its errors, its preview status and changes, its group (by index), and its result once saved; a
# group has its rows (by index), status, the options it creates, and its result. What only the import uses (the head
# product and its fingerprint) stays out.
json.id import.id
json.filename import.filename
json.file_format import.file_format
json.status import.status
json.summary import.summary
# Who uploaded it; none once the user is deleted.
json.user import.user&.slice(:id, :name)
json.expires_at import.expires_at.to_i
json.confirmed_at import.confirmed_at&.to_i
json.completed_at import.completed_at&.to_i
json.created_at import.created_at.to_i
if local_assigns[:details]
  json.rows import.rows
  json.groups(import.groups.map { |group| group.slice('key', 'rows', 'status', 'new_options', 'result') })
end

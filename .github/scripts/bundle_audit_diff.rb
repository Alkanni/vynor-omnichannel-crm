# Compares two `bundle-audit check --format json` reports and fails only on
# findings that the head lockfile adds to the base lockfile. Findings that are
# already in the base are listed as warnings, so a newly published advisory does
# not block unrelated changes; the daily Security audit workflow reports them.
#
# Usage: ruby .github/scripts/bundle_audit_diff.rb BASE_REPORT HEAD_REPORT
require 'json'

def findings(path)
  JSON.parse(File.read(path)).fetch('results').to_h do |result|
    key = result['type'] == 'unpatched_gem' ? [result['gem']['name'], result['advisory']['id']] : [result['type'], result['source']]
    [key, result]
  end
end

def describe(result)
  return "insecure gem source #{result['source']}" unless result['type'] == 'unpatched_gem'

  advisory = result['advisory']
  patched = advisory['patched_versions']
  solution = patched.empty? ? 'no patched version yet' : "upgrade to #{patched.join(', ')}"
  "#{result['gem']['name']} #{result['gem']['version']} #{advisory['id']} (#{advisory['criticality'] || 'unknown'}): " \
    "#{advisory['title']} | Solution: #{solution} | #{advisory['url']}"
end

base = findings(ARGV.fetch(0))
head = findings(ARGV.fetch(1))
added = head.keys - base.keys
existing = head.keys & base.keys

puts "New compared with the base (#{added.size}):"
added.each { |key| puts "  #{describe(head[key])}" }
puts "Already in the base, not blocking (#{existing.size}):"
existing.each { |key| puts "  #{describe(head[key])}" }
puts "Fixed compared with the base: #{(base.keys - head.keys).size}"

if added.any?
  puts "::error title=bundle-audit::#{added.size} advisories are new compared with the base lockfile"
  exit 1
elsif existing.any?
  puts "::warning title=bundle-audit::#{existing.size} advisories are already in the base lockfile; fix them in an Advisory fast-lane issue"
end

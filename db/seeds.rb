# Demo data for local development. For any other environment use:
#   rails fixflow:demo_data    (set CONFIRM=yes in production)
return unless Rails.env.development?

puts "Seeding development data..."
begin
  logins = DemoDataService.load!
rescue DemoDataService::Refused => e
  abort e.message
end

puts ""
puts "✅  Demo data seeded!"
puts "(login via SSO pusat Nathara; demo accounts have NO local password)"
logins.each { |email| puts "    #{email}" }

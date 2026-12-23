namespace :copilot do
  desc 'Asks the real AI the acceptance questions of the Copiloto JR, over fictitious data (TENANT_ID, SUBJECT, REPEAT)'
  task evaluate: :environment do
    tenant = ENV['TENANT_ID'].present? ? Tenant.find(ENV['TENANT_ID']) : Tenant.sole
    report = Copilot::RunEvaluationCommand.call(tenant, subject: ENV['SUBJECT'].presence, repeat: Integer(ENV.fetch('REPEAT', '1'))) do |result|
      puts result, ''
    end

    puts report
    exit(1) unless report.approved?
  end
end

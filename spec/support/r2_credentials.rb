module R2CredentialsHelpers
  def stub_r2_credentials(access_key_id: 'r2-access-key', secret_access_key: 'r2-secret-key')
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    allow(Rails.application.credentials).to receive(:dig).with(:r2, :access_key_id).and_return(access_key_id)
    allow(Rails.application.credentials).to receive(:dig).with(:r2, :secret_access_key).and_return(secret_access_key)
  end
end

RSpec.configure do |config|
  config.include R2CredentialsHelpers
  config.after(:suite) { FileUtils.rm_rf(R2.disk_root) }
end

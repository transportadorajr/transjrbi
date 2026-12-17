require 'rails_helper'

describe 'R2 files saved on disk' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, user_type: :owner) }
  let!(:other_user) { create(:user, tenant: other_tenant, user_type: :owner) }
  let!(:url) do
    client = R2::Client.for(tenant)
    client.upload(key: 'photos/truck.png', io: StringIO.new("\x89PNG\r\n\x1A\nimage".b), content_type: 'image/png')
    client.url(key: 'photos/truck.png')
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit url

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when a user of the tenant is signed in' do
    before { login_as(user, scope: :user) }

    scenario 'shows the file inline' do
      visit url

      expect(page.status_code).to eq(200)
      expect(page.response_headers['Content-Type']).to eq('image/png')
      expect(page.response_headers['Content-Disposition']).to include('inline', 'truck.png')
      expect(page.body.b).to eq("\x89PNG\r\n\x1A\nimage".b)
    end

    scenario 'answers not found for a deleted file' do
      R2::Client.for(tenant).delete(key: 'photos/truck.png')

      visit url

      expect(page.status_code).to eq(404)
    end

    scenario 'answers not found for a forged url' do
      visit r2_file_path('forged-token')

      expect(page.status_code).to eq(404)
    end
  end

  context 'when a user of another tenant is signed in' do
    before { login_as(other_user, scope: :user) }

    scenario 'answers not found' do
      visit url

      expect(page.status_code).to eq(404)
    end
  end
end

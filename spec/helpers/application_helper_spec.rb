require 'rails_helper'

RSpec.describe ApplicationHelper do
  let(:tv) { build(:user, user_type: :tv) }
  let(:operator) { build(:user, user_type: :operator) }

  def sign_in_as(user)
    allow(helper).to receive_messages(user_signed_in?: user.present?, current_user: user)
  end

  describe '#layout_body_data' do
    it 'collapses the menu and reloads a listing for a TV user' do
      sign_in_as(tv)
      allow(helper).to receive(:action_name).and_return('index')

      expect(helper.layout_body_data).to eq(controller: 'sidebar auto-refresh', sidebar_collapsed_value: true,
                                            auto_refresh_interval_value: 300_000)
    end

    it 'reloads a show screen for a TV user' do
      sign_in_as(tv)
      allow(helper).to receive(:action_name).and_return('show')

      expect(helper.layout_body_data[:auto_refresh_interval_value]).to eq(300_000)
    end

    it 'does not reload a form screen for a TV user' do
      sign_in_as(tv)
      allow(helper).to receive(:action_name).and_return('edit')

      expect(helper.layout_body_data).to eq(controller: 'sidebar', sidebar_collapsed_value: true)
    end

    it 'keeps the default menu without reloading for other users' do
      sign_in_as(operator)
      allow(helper).to receive(:action_name).and_return('index')

      expect(helper.layout_body_data).to eq(controller: 'sidebar')
    end
  end

  describe '#auto_refresh_data' do
    it 'adds the reload of the screen for other users' do
      sign_in_as(operator)

      expect(helper.auto_refresh_data(controller: 'reveal'))
        .to eq(controller: 'reveal auto-refresh', auto_refresh_interval_value: 300_000)
    end

    it 'leaves the reload to the layout for a TV user' do
      sign_in_as(tv)

      expect(helper.auto_refresh_data(controller: 'reveal')).to eq(controller: 'reveal')
    end
  end
end

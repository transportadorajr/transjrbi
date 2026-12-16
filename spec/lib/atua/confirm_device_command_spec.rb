require 'rails_helper'

RSpec.describe Atua::ConfirmDeviceCommand do
  let(:tenant) { create(:tenant) }
  let(:registration) { create(:atua_device_registration, tenant:) }
  let(:client) { instance_double(Atua::Client) }
  let(:device) { Atua::Client::Device.new(device_hash: 'a' * 64, device_cookie: "c_ds_dispositivo_transjr_9430=#{'a' * 64}") }

  context 'with the right code' do
    before { allow(client).to receive(:confirm_device).and_return(device) }

    it 'stores the device in the Atua account of the tenant and confirms the registration' do
      session = registration.session

      expect { described_class.call(registration, 'abc123', client:) }.to change(Atua::Account, :count).by(1)

      expect(client).to have_received(:confirm_device).with(session, 'abc123')
      expect(tenant.reload.atua_account).to have_attributes(device_hash: 'a' * 64, device_cookie: "c_ds_dispositivo_transjr_9430=#{'a' * 64}")
      expect(registration.reload).to have_attributes(status_type: 'confirmed', session_state: nil)
    end

    it 'keeps the stored cookie when the Atua does not send a new one' do
      account = create(:atua_account, tenant:, device_cookie: 'c_ds_dispositivo_transjr_9430=old')
      allow(client).to receive(:confirm_device).and_return(device.with(device_cookie: nil))

      expect { described_class.call(registration, 'abc123', client:) }.not_to change(Atua::Account, :count)

      expect(account.reload).to have_attributes(device_hash: 'a' * 64, device_cookie: 'c_ds_dispositivo_transjr_9430=old', username: 'transjr')
    end

    it 'does nothing when the registration is already confirmed' do
      registration.confirm!

      expect(described_class.call(registration, 'abc123', client:)).to eq(registration)
      expect(client).not_to have_received(:confirm_device)
    end
  end

  context 'with a wrong code' do
    before { allow(client).to receive(:confirm_device).and_raise(Atua::DeviceVerificationError, 'Código inválido.') }

    it 'keeps the registration waiting for another try' do
      expect { described_class.call(registration, 'wrong1', client:) }.to raise_error(Atua::DeviceVerificationError, 'Código inválido.')

      expect(registration.reload).to have_attributes(status_type: 'code_sent')
      expect(tenant.reload.atua_account).to be_nil
    end
  end

  context 'with an expired code' do
    let(:registration) { create(:atua_device_registration, tenant:, expires_at: 1.minute.ago) }

    it 'refuses to confirm it' do
      expect { described_class.call(registration, 'abc123', client:) }
        .to raise_error(Atua::DeviceVerificationError, 'O código de verificação expirou. Peça um novo código.')
    end
  end
end

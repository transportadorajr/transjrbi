require 'rails_helper'

RSpec.describe Copilot::Contact do
  it 'requires the tenant, the name, the phone and the profile' do
    contact = described_class.new

    expect(contact).not_to be_valid
    expect(contact.errors.attribute_names).to contain_exactly(:tenant, :name, :phone, :profile_type)
  end

  it 'refuses an unknown profile' do
    expect(build(:copilot_contact, profile_type: 'other')).not_to be_valid
  end

  it 'translates the profiles and the attributes' do
    expect(described_class.enum_options_for_select(:profile_type)).to eq([%w[Motorista driver], %w[Administrativo administrative]])
    expect(described_class.human_attribute_name(:default_plate)).to eq('Placa padrão')
  end

  context 'with a contact created without a status' do
    let!(:contact) { create(:copilot_contact) }

    it 'is active by default and can be deactivated' do
      expect(described_class.activated).to eq([contact])

      contact.update!(activated: false)

      expect(described_class.not_activated).to eq([contact])
    end
  end

  it 'normalizes the default plate' do
    expect(build(:copilot_contact, default_plate: 'abc-1d23').default_plate).to eq('ABC1D23')
    expect(build(:copilot_contact, default_plate: ' ').default_plate).to be_nil
  end

  describe '#phone' do
    it 'stores every format of a mobile as the same number' do
      ['(11) 98888-7777', '11988887777', '+55 11 98888-7777', '5511988887777', '551188887777', '1188887777'].each do |phone|
        expect(build(:copilot_contact, phone:).phone).to eq('5511988887777')
      end
    end

    it 'keeps a landline without the ninth digit' do
      expect(build(:copilot_contact, phone: '(11) 3333-4444').phone).to eq('551133334444')
    end

    it 'accepts a foreign number with its country code' do
      contact = build(:copilot_contact, phone: '+1 555 123-4567')

      expect(contact).to be_valid
      expect(contact.phone).to eq('15551234567')
    end

    it 'refuses a number without area code or too long' do
      %w[98888-7777 55119888877771 011988887777 abc].each do |phone|
        expect(build(:copilot_contact, phone:)).not_to be_valid
      end
    end

    context 'with a registered contact' do
      let!(:contact) { create(:copilot_contact, phone: '5511988887777') }

      it 'is unique in the tenant, whatever the format' do
        duplicate = build(:copilot_contact, tenant: contact.tenant, phone: '(11) 8888-7777')

        expect(duplicate).not_to be_valid
        expect(duplicate.errors).to be_of_kind(:phone, :taken)
      end

      it 'can be repeated in another tenant' do
        expect(build(:copilot_contact, phone: contact.phone)).to be_valid
      end

      it 'finds the contact when WhatsApp omits the ninth digit' do
        expect(described_class.by_phone('551188887777')).to eq([contact])
        expect(described_class.by_phone('+551188887777')).to eq([contact])
        expect(described_class.by_phone('551188886666')).to be_empty
        expect(described_class.by_phone(nil)).to be_empty
      end
    end

    context 'with a foreign contact' do
      let!(:contact) { create(:copilot_contact, phone: '+1 555 123-4567') }

      it 'is found only by the number with the international prefix' do
        expect(described_class.by_phone('+15551234567')).to eq([contact])
        expect(described_class.by_phone('15551234567')).to be_empty
      end
    end
  end

  describe '#effective_driver' do
    let!(:tenant) { create(:tenant) }
    let!(:driver) { create(:driver, tenant:) }
    let!(:employee) { create(:employee, tenant:, driver:) }

    it 'is the driver of the contact or the one of its employee' do
      expect(build(:copilot_contact, tenant:, driver:).effective_driver).to eq(driver)
      expect(build(:copilot_contact, tenant:, employee:).effective_driver).to eq(driver)
      expect(build(:copilot_contact, tenant:).effective_driver).to be_nil
    end

    it 'is required by the driver profile' do
      contact = build(:copilot_contact, tenant:, profile_type: :driver)

      expect(contact).not_to be_valid
      expect(contact.errors).to be_of_kind(:driver, :blank)

      contact.employee = employee

      expect(contact).to be_valid
    end

    context 'with another driver in the tenant' do
      let!(:other_driver) { create(:driver, tenant:) }

      it 'cannot be different from the driver of the employee' do
        contact = build(:copilot_contact, tenant:, employee:, driver: other_driver)

        expect(contact).not_to be_valid
        expect(contact.errors[:driver]).to eq(['não é o motorista vinculado ao funcionário'])
      end
    end
  end

  context 'with a driver and an employee of another tenant' do
    let!(:driver) { create(:driver) }
    let!(:employee) { create(:employee) }

    it 'refuses both' do
      contact = build(:copilot_contact, driver:, employee:)

      expect(contact).not_to be_valid
      expect(contact.errors.to_hash).to eq(
        driver: ['deve ser da mesma empresa do contato'], employee: ['deve ser da mesma empresa do contato'],
      )
    end
  end

  context 'with a contact linked to a driver and an employee' do
    let!(:tenant) { create(:tenant) }
    let!(:driver) { create(:driver, tenant:) }
    let!(:employee) { create(:employee, tenant:) }
    let!(:contact) { create(:copilot_contact, tenant:, driver:, employee:) }

    it 'keeps the contact without the links when they are removed' do
      driver.destroy!
      employee.destroy!

      expect(contact.reload).to have_attributes(driver_id: nil, employee_id: nil)
    end
  end

  context 'with a contact that has a conversation' do
    let!(:message) { create(:copilot_message) }

    it 'removes its conversations and their messages' do
      expect { message.conversation.contact.destroy! }
        .to change(Copilot::Conversation, :count).by(-1)
        .and change(Copilot::Message, :count).by(-1)
    end
  end

  describe '#data_access?' do
    let!(:contact) { create(:copilot_contact, :driver) }
    let!(:administrative) { create(:copilot_contact) }

    it 'requires an active contact and, for a driver, the driver' do
      expect(contact).to be_data_access
      expect(administrative).to be_data_access
      expect(build(:copilot_contact, activated: false)).not_to be_data_access

      contact.driver.destroy!

      expect(contact.reload).not_to be_data_access
    end

    context 'with an employee linked to contacts in different ways' do
      let!(:tenant) { create(:tenant) }
      let!(:driver) { create(:driver, tenant:) }
      let!(:employee) { create(:employee, tenant:, driver:, admitted_on: Date.new(2024, 3, 10)) }
      let!(:contacts) do
        [
          create(:copilot_contact, tenant:, employee:),
          create(:copilot_contact, tenant:, employee:, profile_type: :driver),
          create(:copilot_contact, tenant:, driver:, profile_type: :driver),
        ]
      end

      it 'is lost when the employee is dismissed and returns when the employee is reactivated' do
        EmployeeDismissalForm.new(employee:, dismissed_on: '2026-11-20', severance_paid_on: '').save

        expect(data_access).to eq([false, false, false])
        expect(contacts.map { |contact| contact.reload.activated? }).to eq([true, true, true])

        EmployeeForm.for_employee(employee.reload).save_activation(true)

        expect(employee.reload).to be_dismissed
        expect(data_access).to eq([true, true, true])
      end

      it 'is lost when the employee is deactivated' do
        EmployeeForm.for_employee(employee).save_activation(false)

        expect(data_access).to eq([false, false, false])
      end

      it 'does not return to a contact that was itself deactivated' do
        contacts.first.update!(activated: false)
        employee.update!(activated: false)
        employee.update!(activated: true)

        expect(data_access).to eq([false, true, true])
      end

      def data_access
        contacts.map { |contact| described_class.find(contact.id).data_access? }
      end
    end

    context 'with an active employee and a driver of an inactive one' do
      let!(:tenant) { create(:tenant) }
      let!(:driver) { create(:driver, tenant:) }
      let!(:employee) { create(:employee, tenant:, legal_id: nil) }
      let!(:mixed_contact) { create(:copilot_contact, tenant:, employee:, driver:) }

      before { create(:employee, tenant:, driver:, legal_id: nil, activated: false) }

      it 'requires both employees to be active' do
        expect(mixed_contact).not_to be_data_access
      end
    end
  end

  context 'with a driver contact whose driver was removed' do
    let!(:contact) { create(:copilot_contact, :driver) }

    before { contact.driver.destroy! }

    it 'can be deactivated but not activated again' do
      expect(contact.reload.update(activated: false)).to be(true)
      expect(contact.reload).not_to be_activated

      expect(contact.update(activated: true)).to be(false)
      expect(contact.errors).to be_of_kind(:driver, :blank)
    end
  end

  describe '#formatted_phone' do
    it 'formats Brazilian numbers and keeps the country code of the others' do
      { '11988887777' => '(11) 98888-7777', '1133334444' => '(11) 3333-4444', '+1 555 123-4567' => '+15551234567' }.each do |phone, formatted|
        contact = build(:copilot_contact, phone:)

        expect(contact.formatted_phone).to eq(formatted)
        expect(build(:copilot_contact, phone: formatted).phone).to eq(contact.phone)
      end
      expect(described_class.new.formatted_phone).to be_nil
    end
  end

  describe 'listing scopes' do
    let!(:tenant) { create(:tenant) }
    let!(:driver) { create(:copilot_contact, :driver, tenant:, name: 'Álvaro 100% Lima') }
    let!(:administrative) { create(:copilot_contact, tenant:, name: 'Bruna Reis', activated: false) }

    it 'filters by name, profile and status' do
      expect(described_class.by_name('lima')).to eq([driver])
      expect(described_class.by_name('0% L')).to eq([driver])
      expect(described_class.by_name('%')).to eq([driver])
      expect(described_class.by_profile_type('administrative')).to eq([administrative])
      expect(described_class.statuses).to eq('Ativo' => :active, 'Inativo' => :deactivated)
      expect(described_class.by_status(:deactivated)).to eq([administrative])
    end

    it 'sorts by name ignoring accents' do
      expect(described_class.sorted_by(:name, :asc)).to eq([driver, administrative])
      expect(described_class.sorted_by(:name, :desc)).to eq([administrative, driver])
    end
  end

  describe '#transport_documents' do
    let!(:contact) { create(:copilot_contact, :driver) }
    let!(:administrative) { create(:copilot_contact, tenant: contact.tenant) }
    let!(:document) { create(:atua_transport_document, tenant: contact.tenant, driver_code: contact.driver.code) }
    let!(:other_document) { create(:atua_transport_document, tenant: contact.tenant, driver_code: contact.driver.code + 1) }

    before { create(:atua_transport_document, driver_code: contact.driver.code) }

    it 'lists the documents of the driver, or of the tenant for an administrative contact' do
      expect(contact.transport_documents).to eq([document])
      expect(administrative.transport_documents).to contain_exactly(document, other_document)
    end
  end
end

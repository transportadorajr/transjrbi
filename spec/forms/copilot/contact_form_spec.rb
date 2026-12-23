require 'rails_helper'

RSpec.describe Copilot::ContactForm do
  let!(:tenant) { create(:tenant) }

  def build_form(**attributes)
    described_class.new(tenant:, name: 'Maria Souza', phone: '(11) 98888-7777', profile_type: 'administrative', **attributes)
  end

  describe '#save on create' do
    it 'creates an active administrative contact with normalized values' do
      form = build_form(name: '  Maria   Souza ', default_plate: 'abc-1d23')

      expect { expect(form.save).to be(true) }.to change(Copilot::Contact, :count).by(1)
      expect(Copilot::Contact.last).to have_attributes(tenant:, name: 'Maria Souza', phone: '5511988887777', profile_type: 'administrative',
                                                       default_plate: 'ABC1D23', employee: nil, driver: nil)
      expect(Copilot::Contact.last).to be_activated
    end

    it 'requires the name, the phone and the profile once each' do
      form = described_class.new(tenant:)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly(
        'Nome não pode ficar em branco', 'Telefone não pode ficar em branco', 'Perfil não pode ficar em branco'
      )
    end

    it 'refuses an unknown profile and an invalid phone' do
      form = build_form(profile_type: 'other', phone: '98888-7777')

      expect(form.save).to be_falsey
      expect(form.errors.attribute_names).to contain_exactly(:profile_type, :phone)
      expect(form.phone).to eq('98888-7777')
    end

    it 'requires a driver for the driver profile' do
      form = build_form(profile_type: 'driver')

      expect { form.save }.not_to change(Copilot::Contact, :count)
      expect(form.errors.full_messages).to eq(['Motorista não pode ficar em branco'])
    end
  end

  context 'with a contact that already has the phone' do
    before { create(:copilot_contact, tenant:, phone: '5511988887777') }

    it 'refuses the same number without the ninth digit' do
      form = build_form(phone: '(11) 8888-7777')

      expect(form.save).to be_falsey
      expect(form.errors).to be_of_kind(:phone, :taken)
    end
  end

  context 'with a driver that exists only in Atua' do
    before { create(:atua_vehicle, tenant:, driver_code: 77, driver_name: 'ANTONIO RAMOS') }

    it 'creates the driver together with the contact' do
      form = build_form(profile_type: 'driver', driver_code: 77)

      expect { expect(form.save).to be(true) }.to change(Driver, :count).by(1)
      expect(Copilot::Contact.last.driver).to have_attributes(tenant:, code: 77)
    end

    it 'does not create the driver when the contact is invalid' do
      expect { build_form(name: '', profile_type: 'driver', driver_code: 77).save }.not_to change(Driver, :count)
    end

    context 'when the driver is already registered' do
      let!(:driver) { create(:driver, tenant:, code: 77) }

      it 'reuses it' do
        expect { build_form(profile_type: 'driver', driver_code: 77).save }.not_to change(Driver, :count)
        expect(Copilot::Contact.last.driver).to eq(driver)
      end
    end
  end

  context 'with an employee linked to a driver' do
    let!(:driver) { create(:driver, tenant:, code: 77) }
    let!(:employee) { create(:employee, tenant:, driver:) }

    before { create(:atua_vehicle, tenant:, driver_code: 78, driver_name: 'OUTRO MOTORISTA') }

    it 'accepts the driver profile without choosing the driver' do
      expect(build_form(profile_type: 'driver', employee_id: employee.id).save).to be(true)
      expect(Copilot::Contact.last).to have_attributes(employee:, driver: nil, effective_driver: driver)
    end

    it 'refuses a different driver' do
      form = build_form(profile_type: 'driver', employee_id: employee.id, driver_code: 78)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Motorista não é o motorista vinculado ao funcionário'])
    end
  end

  context 'with an employee and a driver of another tenant' do
    let!(:employee) { create(:employee) }

    before { create(:atua_vehicle, tenant: employee.tenant, driver_code: 99, driver_name: 'MOTORISTA DE OUTRA') }

    it 'neither offers nor accepts them' do
      form = build_form(employee_id: employee.id, driver_code: 99)

      expect(form.available_employees).to be_empty
      expect(form.available_drivers).to be_empty
      expect { form.save }.not_to change(Copilot::Contact, :count)
      expect(form.errors.attribute_names).to contain_exactly(:employee_id, :driver_code)
    end
  end

  describe '#save on update' do
    let!(:driver) { create(:driver, tenant:, code: 55) }
    let!(:employee) { create(:employee, tenant:, activated: false) }
    let!(:contact) { create(:copilot_contact, tenant:, profile_type: 'driver', driver:, employee:, phone: '+1 555 123-4567') }

    it 'keeps the foreign phone, the inactive employee and a driver that left Atua' do
      form = described_class.for_contact(contact)
      form.assign_attributes(name: 'Novo Nome')

      expect(form.phone).to eq('+15551234567')
      expect(form.available_employees).to eq([employee])
      expect(form.save).to be(true)
      expect(contact.reload).to have_attributes(name: 'Novo Nome', phone: '15551234567', driver:, employee:)
    end

    it 'removes the links left blank' do
      form = described_class.for_contact(contact)
      form.assign_attributes(profile_type: 'administrative', driver_code: '', employee_id: '')

      expect(form.save).to be(true)
      expect(contact.reload).to have_attributes(driver: nil, employee: nil, profile_type: 'administrative')
    end
  end

  describe '#save_activation' do
    let!(:contact) { create(:copilot_contact, :driver, tenant:) }

    before { contact.driver.destroy! }

    it 'deactivates a driver contact whose driver was removed and refuses to activate it' do
      expect(described_class.for_contact(contact.reload).save_activation(false)).to be(true)
      expect(contact.reload).not_to be_activated

      form = described_class.for_contact(contact)

      expect(form.save_activation(true)).to be_falsey
      expect(form.errors.full_messages).to eq(['Motorista não pode ficar em branco'])
      expect(contact.reload).not_to be_activated
    end
  end
end

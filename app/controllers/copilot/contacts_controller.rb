module Copilot
  class ContactsController < BaseController
    include Activation

    has_scope :by_name, as: :name
    has_scope :by_phone, as: :phone
    has_scope :by_profile_type, as: :profile_type
    has_scope :by_status, as: :status

    before_action :set_contact, only: %i[edit update activate deactivate]

    def index
      authorize!(:read, :copilot_contacts)

      contacts = current_tenant.copilot_contacts
      counted_contacts = apply_scopes(contacts, params.except(:status))

      @contacts = listing_page(apply_sort(apply_scopes(contacts).preload(:driver, employee: :driver), :name, :id))
      @driver_names = driver_names(@contacts)
      @total_count = counted_contacts.count
      @active_count = counted_contacts.activated.count
      @inactive_count = counted_contacts.not_activated.count
    end

    def new
      authorize!(:create, :copilot_contacts)

      @contact_form = ContactForm.new(tenant: current_tenant)
    end

    def edit
      authorize!(:update, :copilot_contacts)

      @contact_form = ContactForm.for_contact(@contact)
    end

    def create
      authorize!(:create, :copilot_contacts)

      @contact_form = ContactForm.new(tenant: current_tenant, **contact_params)

      if @contact_form.save
        redirect_to copilot_contacts_path, notice: t('.success')
      else
        flash.now[:alert] = @contact_form.errors.full_messages.to_sentence
        render :new, status: :unprocessable_content
      end
    end

    def update
      authorize!(:update, :copilot_contacts)

      @contact_form = ContactForm.for_contact(@contact)
      @contact_form.assign_attributes(contact_params)

      if @contact_form.save
        redirect_to copilot_contacts_path, notice: t('.success')
      else
        flash.now[:alert] = @contact_form.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_content
      end
    end

    private

    def authorize_activation!
      authorize!(:update, :copilot_contacts)
    end

    def activation_form
      ContactForm.for_contact(@contact)
    end

    def set_contact
      @contact = current_tenant.copilot_contacts.find(params.expect(:id))
    end

    def driver_names(contacts)
      codes = contacts.filter_map { |contact| contact.effective_driver&.code }

      current_tenant.atua_vehicles.drivers.where(driver_code: codes).to_h { |driver| [driver.driver_code, driver.driver_name] }
    end

    def contact_params
      params.expect(copilot_contact: %i[name phone profile_type employee_id driver_code default_plate active])
    end
  end
end

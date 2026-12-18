module Atua
  class SaveComponentChangesCommand
    Result = Data.define(:created, :updated, :removed, :skipped)

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
      @counts = Hash.new(0)
    end

    def call
      VehicleComponentChange.transaction do
        release_removed_expenses
        expenses.find_each { |expense| save(expense) }
      end

      Result.new(created: counts[:created], updated: counts[:updated], removed: counts[:removed], skipped: counts[:skipped])
    end

    private

    attr_reader :tenant, :counts

    def expenses
      tenant.atua_expenses.active.component_changes.where(plate: tractor_plates).preload(:vehicle_component_change)
    end

    def release_removed_expenses
      tenant.vehicle_component_changes.where(atua_expense_id: tenant.atua_expenses.removed_from_atua.select(:id)).find_each do |change|
        change.created_by_id ? change.update!(atua_expense: nil) : change.destroy!
        counts[:removed] += 1
      end
    end

    def save(expense)
      change = expense.vehicle_component_change
      return counts[:skipped] += 1 if change && !change.odometer_review?

      manual = change.nil? && manual_change(expense)
      return link(manual, expense) if manual

      change ||= tenant.vehicle_component_changes.new(atua_expense: expense)
      changed_on = expense.document_on || expense.posted_on
      odometer_km, review = odometer(expense, change, changed_on) if changed_on
      return counts[:skipped] += 1 if odometer_km.nil?

      change.assign_attributes(plate: expense.plate, component_type: expense.component_type, changed_on:, odometer_km:, odometer_review: review)
      change.interval_km ||= interval_km(change)
      counts[change.new_record? ? :created : :updated] += 1 if change.changed?
      change.save!
    end

    def manual_change(expense)
      tenant.vehicle_component_changes.find_by(
        atua_expense_id: nil, plate: expense.plate, component_type: expense.component_type, changed_on: expense.document_on || expense.posted_on,
      )
    end

    def link(change, expense)
      change.update!(atua_expense: expense)
      counts[:updated] += 1
    end

    def odometer(expense, change, changed_on)
      km = ExtractOdometerCommand.call(expense.description)
      previous = previous_km(expense.plate, changed_on, change)
      return [km, false] if km && (previous.nil? || km >= previous)

      [Vehicles::CurrentOdometerCommand.call(tenant, [expense.plate], on: changed_on)[expense.plate]&.current_km, true]
    end

    def previous_km(plate, changed_on, change)
      [
        tenant.vehicle_component_changes.not_odometer_review.where(plate:, changed_on: ..changed_on).where.not(id: change.id).maximum(:odometer_km),
        tenant.maintenance_orders.where(plate:, opened_at: ..changed_on.end_of_day).where.not(status_type: :cancelled).maximum(:odometer_km),
        tenant.atua_vehicles.active.where(plate:, odometer_updated_at: ..changed_on.end_of_day).maximum(:odometer_km),
      ].compact.max
    end

    def interval_km(change)
      last_interval = tenant.vehicle_component_changes.where(plate: change.plate, component_type: change.component_type)
        .where.not(id: change.id).where(interval_km: 1..).order(changed_on: :desc, id: :desc).pick(:interval_km)

      last_interval || VehicleComponentChange.default_interval_km(change.component_type) || 0
    end

    def tractor_plates
      @tractor_plates ||= tenant.atua_vehicles.own_tractors.distinct.pluck(:plate)
    end
  end
end

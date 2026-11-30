require 'rails_helper'
require Rails.root.join('db/migrate/20261130144402_add_area_type_to_job_positions')

RSpec.describe AddAreaTypeToJobPositions do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  after { JobPosition.reset_column_information }

  context 'when the tenants already have job positions' do
    let!(:tenant) { create(:tenant) }
    let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }

    before do
      migration.down
      JobPosition.reset_column_information
      [
        [tenant, 'MOTORISTA DE CARRETA'], [tenant, 'MANOBRISTA'], [tenant, 'MECÂNICO'], [tenant, 'ENCARREGADO DE OFICINA'],
        [tenant, 'FAXINEIRA'], [other_tenant, 'MOTORISTA DE RODOTREM'], [other_tenant, 'AUXILIAR DE MECÂNICO']
      ].each do |owner, name|
        ActiveRecord::Base.connection.execute(ActiveRecord::Base.sanitize_sql_array([<<~SQL.squish, owner.id, name]))
          INSERT INTO job_positions (tenant_id, name, created_at, updated_at) VALUES (?, ?, NOW(), NOW())
        SQL
      end
    end

    it 'classifies the job positions of every tenant by area' do
      migration.up
      JobPosition.reset_column_information

      expect(JobPosition.order(:tenant_id, :name).pluck(:tenant_id, :name, :area_type)).to eq(
        [
          [tenant.id, 'ENCARREGADO DE OFICINA', 'mechanic'], [tenant.id, 'FAXINEIRA', 'administrative'],
          [tenant.id, 'MANOBRISTA', 'driver'], [tenant.id, 'MECÂNICO', 'mechanic'], [tenant.id, 'MOTORISTA DE CARRETA', 'driver'],
          [other_tenant.id, 'AUXILIAR DE MECÂNICO', 'mechanic'], [other_tenant.id, 'MOTORISTA DE RODOTREM', 'driver']
        ],
      )
    end
  end
end

# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

if ENV['ADMIN_USER_EMAIL'].present? && ENV['ADMIN_USER_PASSWORD'].present?
  Admin::User.find_or_create_by!(email: ENV['ADMIN_USER_EMAIL'].strip.downcase) do |admin_user|
    admin_user.name = ENV.fetch('ADMIN_USER_NAME', 'Administrador')
    admin_user.password = ENV.fetch('ADMIN_USER_PASSWORD')
  end
end

{
  'users' => { name: 'Usuários', writable: true },
  'transport_documents' => { name: 'CT-es', writable: false },
  'manifests' => { name: 'Manifestos', writable: false },
  'customers' => { name: 'Clientes', writable: false },
  'drivers' => { name: 'Motoristas', writable: true },
  'vehicles' => { name: 'Veículos', writable: false },
  'expenses' => { name: 'Despesas', writable: false },
  'advance_icms' => { name: 'ICMS antecipado', writable: false },
  'customer_groups' => { name: 'Grupos de clientes', writable: true },
  'product_groups' => { name: 'Grupos de produtos', writable: true },
  'commission_rules' => { name: 'Regras de comissão', writable: true },
  'freight_split_rules' => { name: 'Regras de rateio', writable: true },
  'freight_split_summary' => { name: 'Rateio de exportação', writable: false },
  'export_plants' => { name: 'Plantas de exportação', writable: true },
  'export_shortcuts' => { name: 'Atalhos da exportação', writable: true },
  'freight_expenses' => { name: 'Despesas de frete', writable: false },
  'tonnage_rates' => { name: 'Custos por tonelada', writable: true },
  'company' => { name: 'Dados da empresa', writable: true },
  'insurance_rates' => { name: 'Alíquotas de seguro', writable: true },
  'anticipation_rates' => { name: 'Taxas de antecipação', writable: true },
  'freight_billing' => { name: 'Faturamento', writable: false },
  'trips' => { name: 'Viagens', writable: false },
  'export_summary' => { name: 'Resumo da exportação', writable: false },
  'fleet_productivity' => { name: 'Produtividade de frota', writable: false },
  'third_party_return' => { name: 'Retorno dos terceiros', writable: false },
  'macro_regions' => { name: 'Macro regiões', writable: true },
  'truck_groups' => { name: 'Grupos de caminhões', writable: true },
  'own_fleet' => { name: 'Frota própria', writable: true },
  'empty_legs' => { name: 'Deslocamento vazio', writable: true },
  'excluded_issuers' => { name: 'Emissores desconsiderados', writable: true },
  'route_distances' => { name: 'Trechos de km', writable: true },
  'holidays' => { name: 'Feriados', writable: true },
  'revenue_projection' => { name: 'Projeção de faturamento', writable: false },
  'revenue_projection_notes' => { name: 'Anotações da projeção', writable: true },
  'revenue_goals' => { name: 'Metas de faturamento', writable: true },
  'goals' => { name: 'Painel de metas', writable: false },
  'app' => { name: 'Acesso completo (app)', writable: false },
  'maintenance' => { name: 'Módulo de manutenção', writable: false },
  'maintenance_orders' => { name: 'Ordens de serviço', writable: true },
  'workshop_employees' => { name: 'Funcionários da oficina', writable: true },
  'suppliers' => { name: 'Fornecedores', writable: true },
  'maintenance_parts' => { name: 'Peças da manutenção', writable: true },
  'maintenance_services' => { name: 'Serviços da manutenção', writable: true },
  'vehicle_component_changes' => { name: 'Trocas na estrada', writable: true },
  'component_change_alerts' => { name: 'Alertas de troca', writable: false },
  'vehicle_availability' => { name: 'Disponibilidade da frota', writable: false },
  'logistics_absences' => { name: 'Folgas e férias (logística)', writable: false },
  'driver_availability' => { name: 'Disponibilidade de motoristas', writable: false },
  'cargo_shipments' => { name: 'Programação de embarques', writable: true },
  'export_shipments' => { name: 'Cargas de exportação', writable: true },
  'cargo_shipment_freight' => { name: 'Valores do frete da carga', writable: true },
  'hr' => { name: 'Módulo de RH', writable: false },
  'hr_pendencies' => { name: 'Pendências do RH', writable: false },
  'employees' => { name: 'Funcionários', writable: true },
  'job_positions' => { name: 'Cargos', writable: true },
  'work_schedules' => { name: 'Escala de folgas', writable: true },
  'vacations' => { name: 'Férias', writable: true },
  'risk_assessments' => { name: 'Gerenciadoras de risco', writable: true },
  'life_insurances' => { name: 'Seguro de vida', writable: true },
  'emergency_contacts' => { name: 'Contatos de emergência', writable: true },
  'time_cards' => { name: 'Cartão ponto', writable: true },
  'disciplinary_actions' => { name: 'Advertências e suspensões', writable: true },
  'gerensat_docs' => { name: 'Documentação Gerensat', writable: false },
  'integrations' => { name: 'Integrações', writable: true },
  'copilot_connection' => { name: 'Conexão do Copiloto', writable: true },
  'copilot_contacts' => { name: 'Contatos do Copiloto', writable: true },
  'copilot_faqs' => { name: 'Perguntas do Copiloto', writable: true },
  'copilot_metrics' => { name: 'Métricas do Copiloto', writable: false },
  'whatsapp_conversations' => { name: 'Conversas do WhatsApp', writable: false },
}.each do |slug, attributes|
  Resource.find_or_create_by!(slug:) do |resource|
    resource.assign_attributes(attributes)
  end
end

Resource.activated.where(slug: 'export_billing').update_all(activated_at: nil)

Flipper.add(Dashboard::Trip::FEATURE)
Flipper.add(MaintenanceOrder::FEATURE)
Flipper.add(Hr::FEATURE)
Flipper.add(ExportPlant::FEATURE)

Tenant.find_each do |tenant|
  EmptyLegs::CalculateAllCommand.call(tenant) if Tomtom.configured?(tenant)
  CustomerGroups::BackfillCommand.call(tenant)
  FreightSplitRules::SeedCommand.call(tenant)
  FreightExpenses::CalculateTarpLiningCommand.call(tenant)
  TruckGroups::BackfillCommand.call(tenant)
  ProductGroups::BackfillCommand.call(tenant)
  Holidays::SeedNationalCommand.call(tenant)
  Employees::SeedCommand.call(tenant)
  Employees::SeedAdmissionsCommand.call(tenant)
  Employees::BackfillLegalIdsCommand.call(tenant)
  Vacations::SeedCommand.call(tenant)
  RiskAssessments::SeedCommand.call(tenant)
  LifeInsurances::SeedCommand.call(tenant)
  EmergencyContacts::SeedCommand.call(tenant)
end

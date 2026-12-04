module Employees
  class BackfillLegalIdsCommand
    PATH = Rails.root.join('db/seeds/employee_legal_ids.json')

    class << self
      def call(tenant, path: PATH)
        new(tenant, path).call
      end
    end

    def initialize(tenant, path)
      @tenant = tenant
      @path = path
    end

    def call
      data.fetch('employees').each { |attributes| backfill(attributes) }
    end

    private

    attr_reader :tenant, :path

    def data
      @data ||= JSON.parse(File.read(path))
    end

    def backfill(attributes)
      employee = find_employee(attributes.fetch('company_type'), attributes.fetch('name'))
      legal_id = attributes.fetch('legal_id')
      return if employee.nil? || employee.legal_id.present? || tenant.employees.exists?(legal_id:)

      employee.update!(legal_id:)
    end

    def find_employee(company_type, name)
      report_name = normalize(name)
      candidates = employees_by_company.fetch(company_type, []).select { |employee| same_name?(normalize(employee.name), report_name) }

      candidates.sole if candidates.one?
    end

    def same_name?(employee_name, report_name)
      return employee_name == report_name if report_name.length < SeedCommand::TRUNCATED_NAME_LENGTH

      employee_name.start_with?(report_name)
    end

    def employees_by_company
      @employees_by_company ||= tenant.employees.group_by(&:company_type)
    end

    def normalize(name)
      I18n.transliterate(name.to_s).squish.upcase
    end
  end
end

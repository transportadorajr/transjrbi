module CustomerGroups
  class BackfillCommand
    RENAMED_GROUPS = {
      'ARCELORMITTAL' => 'ARCELOR',
      'MOINHO REGIO' => 'RÉGIO',
    }.freeze
    GROUPS = {
      'TERRAFEC' => ['2JM', 'TERRAFEC', 'TERRINHA ALIMENTOS'],
      'VIRGINIA' => ['VIRGINIA'],
      'MOVISTAR' => ['MOVISTAR'],
      'CONSOLATA' => ['CONSOLATA'],
      'ARCELOR' => ['ARCELOR'],
      'RÉGIO' => ['MOINHO REGIO'],
      'USIMINAS' => ['USIMINAS'],
      'RIO AZUL' => ['REFARE'],
      'ALAMEDA' => ['ALFLEN'],
      'TRADIÇÃO' => ['ALIMENTOS TRADICAO'],
      'INDEMIL' => ['INDEMIL'],
      'UNIDAS' => ['UNIDAS DISTRIBUIDORA'],
      'PANORAMA' => ['PANORAMA MAT'],
      'COAGRU' => ['COAGRU'],
      'CASA DO TRIGO' => ['CASA DO TRIGO'],
      'ACB' => ['BEBIDAS ACB'],
      'BIGOLIN' => ['BIGOLIN'],
      'ARAUCO' => ['ARAUCO'],
      'GERDAU' => ['GERDAU'],
      'RUDOLF' => ['RUDOLF SIZING'],
      'MULTIAMIDOS' => ['MULTIAMIDOS'],
      'SOORO' => ['SOORO'],
    }.freeze
    TOLL_REIMBURSED_GROUPS = %w[INDEMIL SOORO].freeze
    ADVANCE_ICMS_GROUPS = %w[GERDAU].freeze
    EXPORT_SUMMARY_GROUPS = %w[ARCELOR USIMINAS].freeze
    CARGO_SHIPMENT_GROUPS = ['VIRGINIA', 'ALAMEDA', 'UNIDAS', 'USIMINAS', 'ARCELOR', 'GERDAU', 'RIO AZUL', 'INDEMIL'].freeze
    ORDER_NUMBER_GROUPS = %w[INDEMIL].freeze
    CITY_GROUPS = %w[ARCELOR GERDAU USIMINAS].freeze

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      rename_groups
      groups = GROUPS.map { |name, terms| find_or_create_group(name, terms) }

      AssignCommand.call(tenant)
      groups.each { |group| RegroupCommand.call(group) }

      groups
    end

    private

    attr_reader :tenant

    def rename_groups
      RENAMED_GROUPS.each do |old_name, name|
        next if tenant.customer_groups.exists?(name:)

        tenant.customer_groups.find_by(name: old_name)&.update!(name:)
      end
    end

    def find_or_create_group(name, terms)
      group = tenant.customer_groups.create_with(activated_at: Time.current, toll_reimbursed: TOLL_REIMBURSED_GROUPS.include?(name),
                                                 pays_advance_icms: ADVANCE_ICMS_GROUPS.include?(name),
                                                 in_export_summary: EXPORT_SUMMARY_GROUPS.include?(name),
                                                 in_cargo_shipments: CARGO_SHIPMENT_GROUPS.include?(name),
                                                 requires_order_number: ORDER_NUMBER_GROUPS.include?(name),
                                                 classified_by_city: CITY_GROUPS.include?(name))
        .find_or_create_by!(name:)
      group.update!(terms:) if group.terms.empty?
      group
    end
  end
end

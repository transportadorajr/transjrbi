module Copilot
  class ExecuteToolCommand
    TOOLS = {
      'ordens_e_infos' => { command: 'Copilot::FindOrdersCommand', arguments: %i[plate number] },
      'agenda_manutencao' => { command: 'Copilot::FindMaintenanceCommand', arguments: %i[plate] },
      'proxima_carga' => { command: 'Copilot::FindNextShipmentsCommand', arguments: %i[plate] },
      'duvidas_frequentes' => { command: 'Copilot::SearchFaqsCommand', arguments: %i[question] },
      'falar_com_atendente' => { command: 'Copilot::RequestAttendantCommand', arguments: %i[reason] },
    }.freeze

    class << self
      def call(contact, name, arguments = {})
        new(contact, name, arguments).call
      end

      def definitions
        TOOLS.map do |name, tool|
          OpenAi::Tool.build(name:, description: I18n.t("copilot.tools.#{name}.description"), parameters: parameters(name, tool.fetch(:arguments)))
        end
      end

      private

      def parameters(name, arguments)
        properties = arguments.index_with { |argument| { type: %w[string null], description: I18n.t("copilot.tools.#{name}.#{argument}") } }

        { type: 'object', properties:, required: arguments.map(&:to_s), additionalProperties: false }
      end
    end

    def initialize(contact, name, arguments)
      @contact = contact
      @tool = TOOLS[name.to_s]
      @arguments = arguments.to_h.symbolize_keys
    end

    def call
      return { status: :no_access } unless contact&.data_access?
      return { status: :unknown_tool } if tool.nil?

      tool.fetch(:command).constantize.call(contact, **arguments.slice(*tool.fetch(:arguments)))
    end

    private

    attr_reader :contact, :tool, :arguments
  end
end

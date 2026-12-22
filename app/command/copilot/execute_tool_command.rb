module Copilot
  class ExecuteToolCommand
    TOOLS = {
      'ordens_e_infos' => { command: 'Copilot::FindOrdersCommand', arguments: %i[plate number] },
      'agenda_manutencao' => { command: 'Copilot::FindMaintenanceCommand', arguments: %i[plate] },
      'duvidas_frequentes' => { command: 'Copilot::SearchFaqsCommand', arguments: %i[question] },
    }.freeze

    class << self
      def call(contact, name, arguments = {})
        new(contact, name, arguments).call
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

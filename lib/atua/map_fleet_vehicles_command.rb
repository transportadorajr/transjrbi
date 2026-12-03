module Atua
  class MapFleetVehiclesCommand < MapReportCommand
    REPORT = 'rel_veiculo_detalhado'.freeze
    COLUMNS = {
      'cd_veiculo' => %i[code integer],
      'ds_placa' => %i[plate plate],
      'vl_ultimo_kilometro' => %i[odometer_km integer],
    }.freeze
    RAW_COLUMNS = %w[
      id_situacao id_tipo dt_ano_fabricacao id_categoria dt_ano_modelo dt_aquisicao dt_baixa nr_motor dt_vigencia
      vl_depreciacao_ano vl_atual nm_marca ds_modelo nr_chassi nr_renavam nr_certificado id_proprietario_veiculo dt_alteracao
      cd_veiculo_conjunto cd_pessoa_proprietario_doc nm_pessoa_proprietario_doc cd_pessoa_proprietario nm_pessoa_proprietario
      cd_marca nr_frota id_situacao_operacional vl_veiculo vl_tara nr_crlv dt_emissao_crlv nr_eixo vl_cmt vl_comprimento
      vl_largura vl_mercado dt_vcto_seguro dt_vcto_ipva cd_pessoa_transportadora cd_motorista nm_motorista nr_telefone_motorista
      nr_cpf_motorista nr_cnh nm_unidade_centro_custo_conjunto nm_unidade_centro_custo
    ].freeze
    REQUIRED_COLUMNS = %w[cd_veiculo ds_placa vl_ultimo_kilometro].freeze

    private

    def map(rows)
      rows.map { |row| map_columns(row) }
    end
  end
end

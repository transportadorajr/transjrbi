# Cargas de exportação

A tela **Cargas de exportação** guarda as cargas que a frota leva de Foz do Iguaçu para a Argentina e o
Paraguai. Ela fica no menu **Exportações > Cargas de exportação** e aparece para quem tem a permissão
**Cargas de exportação**.

Estas cargas ficam separadas das nacionais. Elas não aparecem na **Programação de embarques**, e as
nacionais não aparecem aqui.

## Cadastrar uma carga

1. Abra **Exportações > Cargas de exportação** e toque em **Nova Carga de Exportação**.
2. Escolha o **Remetente**, o **Destinatário** e o **Produto**.
3. Preencha as **Toneladas** e a data de **Chegada no terminal**.
4. Preencha as **Notas fiscais nacionais**. O campo é obrigatório.
5. Se o veículo já tem data para sair, preencha a **Saída do veículo**, o **Motorista**, a **Placa do cavalo**
   e a **Placa da carreta**.
6. Se quiser, preencha os valores.
7. Toque em **Cadastrar Carga**.

A **Origem** é sempre Foz do Iguaçu/PR, e o país vem do destinatário:

- **Argentina:** Acindar Tablada, Acindar Mercedes e Ferrosider.
- **Paraguai:** Aceros PY e Ferropar PY.

Em **Notas fiscais nacionais**, escreva só os números das notas. Se houver mais de uma, separe por vírgula, por
exemplo: 492998, 492997. Uma carga cadastrada antes de o campo existir continua na lista, e as notas são pedidas
quando ela for alterada.

Enquanto o produto espera no terminal, a saída, o motorista e as placas podem ficar em branco. Com a data de
saída preenchida, os três passam a ser obrigatórios. Aparecem só os motoristas ativos e os cavalos e as
carretas ativos da frota própria.

## Valores

Todos são opcionais, em reais, e valem para a viagem inteira:

- **Pedágio argentino**, que aparece só nas cargas para a Argentina. Se o destinatário mudar para o Paraguai,
  o valor é apagado ao salvar.
- **Custo aduaneiro**.
- **Valor do frete**, que aparece só para quem tem a permissão **Valores do frete da carga**. Ele pode ficar em
  branco até ser definido.

Estes valores ainda não entram nos números do faturamento.

## Situações

- **No terminal:** o veículo ainda não saiu, ou a data de saída está no futuro.
- **Saiu:** a data de saída já chegou. A mudança é automática.
- **Cancelada:** a carga não vai mais ser levada. Ela não é excluída e pode ser reaberta.

## Alterar, cancelar ou reabrir

Abra a carga e toque em **Alterar**, **Cancelar carga** ou **Reabrir carga**. As mesmas opções ficam na linha
da lista.

## Filtros e exportação

A lista mostra todas as cargas, da chegada mais recente para a mais antiga. No botão de filtros dá para
escolher o período de chegada, o remetente, o destinatário, o país, o produto e a situação. A lista pode ser
exportada em PDF e em Excel, com as notas fiscais nacionais.

## O que esta tela não faz

- O motorista não recebe aviso por WhatsApp.
- O caminhão pode continuar aparecendo como disponível em **Caminhões a alocar**, na Programação de embarques.
  Confira as cargas de exportação antes de encaminhar uma carga nacional.

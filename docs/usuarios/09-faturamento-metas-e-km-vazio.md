# Faturamento, metas e KM vazio

Como ler os números das telas **Faturamento**, **Metas**, **Deslocamento vazio**, **Manifestos** e **CT-es**.

## MDF-e substituído

Quando a carga de um MDF-e aberto segue em outro MDF-e, com outro caminhão, o primeiro deixa de contar como
viagem. A página dele mostra a etiqueta **Substituído** e o link do MDF-e que vale. Isso só acontece quando
todos os CT-es dele já estão no outro MDF-e, com a placa atual do CT-e.

## Metas por veículo

As linhas da aba **Veículos** somam o faturado do mês. Além das placas da frota própria, aparecem, quando têm
faturamento:

- **Terceiro**: placas de fora da frota própria.
- **Internacionais**: placas usadas no faturamento internacional.
- **Frota própria fora das metas**: veículos próprios que ainda não estão no cadastro da frota própria. As
  placas aparecem abaixo do nome.
- **Sem placa**: CT-es sem a placa do veículo.

Quando a soma das metas dos veículos é menor que a meta da transportadora, a tela mostra o valor que falta
distribuir.

## Clientes sem grupo no Faturamento

Os clientes sem grupo ficam em uma única linha, **Sem grupo**, com os nomes dos tomadores abaixo. No Excel, os
nomes ficam na coluna **Tomadores sem grupo**. Para tirar um cliente dessa linha, coloque-o em um grupo de
clientes.

## Conferir um KM vazio

A etiqueta **Conferir** aparece no **Deslocamento vazio** em dois casos:

- o MDF-e repete a carga de outro MDF-e;
- a viagem começou antes do encerramento da anterior e o trecho vazio passa de 50 km.

Para resolver:

1. Abra a viagem. Se os horários se sobrepõem, as duas viagens aparecem lado a lado.
2. Clique em **Registrar conferência**.
3. Escolha **Confirmar o KM vazio** ou **Desconsiderar no KM vazio** e escreva o motivo.

O alerta não muda nenhum valor. Só a decisão de desconsiderar tira o KM vazio da viagem. O histórico, com
quem decidiu, quando e por quê, fica na página da viagem e na página do MDF-e.

## Data dos CT-es

A tela **CT-es** mostra e usa só a data de emissão, a mesma do **Faturamento**. A lista começa pelos emitidos mais
recentemente, e os filtros de período, o PDF e o Excel seguem essa data.

## Troca de placa no CT-e

Quando a placa ou o motorista do CT-e foi corrigido no Atua, a página do CT-e mostra a **Placa original**, a
placa atual e o texto da correção. A placa original só é guardada nas trocas importadas depois
desta novidade. Nas anteriores aparece **Não informada**.

No Excel dos CT-es, a coluna **MDF-e do cálculo** traz o MDF-e usado no KM e no frete por km. Os demais ficam
em **Outros MDF-es vinculados**.

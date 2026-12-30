# Retorno dos terceiros

A tela **Retorno dos terceiros** mostra quanto a empresa ganhou com as cargas da Gerdau levadas
por caminhões de terceiros. Ela fica no menu **Inteligência > Retorno dos terceiros** e aparece
para quem tem a permissão de Retorno dos terceiros.

## Quem é terceiro

É terceiro todo caminhão cuja placa não está na tela **Frota própria**. Enquanto a frota própria
não estiver cadastrada, o sistema não consegue separar os terceiros e a tela fica vazia, com um
aviso.

## O que a tela mostra

- **Frete cobrado:** o frete dos CT-es da Gerdau emitidos no período com placa de terceiro.
- **Pago aos terceiros:** o frete do motorista terceiro, informado no contrato de frete da
  viagem. Quando uma viagem tem vários CT-es, esse valor é dividido entre eles pelo frete de cada
  um.
- **Guias de ICMS:** o ICMS que a empresa recolhe em guia para cada CT-e. Vale o valor da guia
  lançada na Atua. Enquanto ela não é lançada, a tela usa o ICMS do CT-e e avisa quanto ainda
  está nessa situação e quais são os CT-es sem guia. Toque no número para abrir o CT-e e
  conferir.
- **INSS patronal:** a parte do INSS que a empresa paga sobre o frete do motorista autônomo,
  informada na Atua. O INSS e o SEST/SENAT retidos do motorista não aparecem aqui, porque já
  fazem parte do valor pago ao terceiro.
- **Custo financeiro:** o custo de antecipar os títulos no banco, calculado sobre o frete
  cobrado. A taxa da Gerdau é de 1,30% e pode ser alterada em **Cadastros > Taxas de
  antecipação**.
- **Retorno da JR:** o frete cobrado menos o que foi pago aos terceiros, as guias de ICMS, o INSS
  patronal e o custo financeiro.
- **Margem:** quanto o retorno representa do frete cobrado.

Logo abaixo, a tabela **Retorno por placa** soma esses valores para cada caminhão terceiro, e a
tabela **Embarques** mostra cada CT-e. As colunas **ICMS**, **INSS** e
**Financeiro** aparecem em telas largas; no celular e em telas menores, veja os custos nos totais do
topo e no Excel. Toque no número do CT-e para ver os detalhes dele.

Um CT-e marcado com **Sem frete do terceiro** ainda não tem o frete do motorista informado no
contrato de frete. Enquanto isso, o retorno dele aparece maior do que o real.

Um CT-e marcado com **Sem guia de ICMS** ainda não tem a guia lançada na Atua. Depois do lançamento,
a marca some na próxima atualização dos dados da Atua.

## Período

A tela abre no mês atual. Use os atalhos **Mês**, **Mês passado**, **Sem. atual** e **Sem.
passada** ou o botão de filtros para escolher outras datas de emissão. O botão de Excel baixa as
duas tabelas.

## Terceiros nas outras telas

- Em **Faturamento**, os terceiros continuam no faturamento geral, com o frete pago a eles
  e o INSS patronal descontados do frete líquido. O custo financeiro é descontado de todas as
  cargas da Gerdau, inclusive as da frota própria.
- O KM vazio dos terceiros não entra no **Faturamento**, no **Deslocamento vazio** nem na
  **Produtividade de frota**, porque a empresa não paga o retorno vazio de um caminhão terceiro.

# Programação de embarques

A tela **Programação de embarques** substitui a planilha de programação: nela ficam as cargas
que precisam ser carregadas, a data de carregamento e o motorista encaminhado para cada uma.
Ela fica no menu **Logística > Programação de embarques** e aparece para quem tem permissão de
Programação de embarques.

## Cadastrar uma carga

1. Abra **Logística > Programação de embarques** e toque em **Nova Carga**.
2. Preencha o **Cliente**, a **Data de carregamento**, a **Cidade de origem** e o destino.
   Quando só o estado do destino for conhecido (por exemplo, "SP"), deixe a cidade em branco e
   preencha apenas a **UF de destino**.
3. Se quiser, informe as **Toneladas**, o **Tipo de conjunto** que a carga exige (Rodotrem,
   Quarto eixo, LS…) e as **Observações**.
4. Marque **Carga prioritária** para destacar a carga em amarelo na lista, como era feito na
   planilha.
5. Toque em **Cadastrar Carga**.

A cidade de origem é escolhida entre as cidades cadastradas em **Cadastros > Cidades**.

## Encaminhar uma carga

Ao alterar a carga, escolha o **Motorista** da frota que vai carregá-la. Para um terceiro ou
outro encaminhamento, escreva no campo **Terceiro ou outro encaminhamento**. Assim que um dos
dois é preenchido, a carga passa de **Aberta** para **Encaminhada**.

## Caminhões a alocar

Abaixo das cargas, o quadro **Caminhões a alocar** mostra os caminhões que vão ficar livres
para carregar:

- **Chegando:** motoristas da frota com viagem aberta (MDF-e) cujo destino final fica na região.
  Para cada um aparecem a placa, o tipo de conjunto (calculado pelos eixos do CT-e), a cidade de
  destino e a data de início da viagem.
- **Disponível:** motoristas da frota que estão hoje sem viagem, folga ou férias.

### Previsão de chegada

Para quem está chegando, a coluna **Previsão de chegada** mostra a data e a hora em que o
caminhão deve chegar ao destino, calculadas pelo rastreamento (Gerensat), com a situação da
viagem logo abaixo (por exemplo, "No prazo" ou "Atrasado"). Em telas maiores, como no
computador, aparecem também quantos quilômetros faltam e a última posição do caminhão, com a
data e a hora em que o rastreador enviou essa posição.

- Confira a hora da posição: quando o rastreador fica sem sinal, a posição pode ser de horas
  atrás.
- A previsão só existe quando a viagem tem uma solicitação de monitoramento (SM) aberta no
  rastreamento. Sem ela, aparece **Sem previsão**.
- A previsão e a posição são buscadas no rastreamento a cada 15 minutos.
- Os caminhões com previsão aparecem primeiro, do que chega antes para o que chega depois.

Ao encaminhar uma carga, as cargas com carregamento antes da chegada prevista aparecem com o
aviso **antes da chegada**. Elas ainda podem ser escolhidas, porque a previsão pode mudar.

A região é a escolhida no filtro **Região de origem**. Sem filtro, o quadro usa as regiões das
cidades marcadas como base em **Cadastros > Cidades**.

Para dar uma carga a um caminhão, toque no ícone de caminhão (**Encaminhar carga**) na linha do
motorista. Aparecem só as cargas abertas da região, com carregamento de hoje em diante, que não
exigem um tipo de conjunto diferente do caminhão. Escolha a carga e toque em **Encaminhar**: a
carga passa para **Encaminhada** e o motorista deixa de contar em **Caminhões a alocar**.

Motoristas em viagem que não têm cadastro de funcionário aparecem com o nome do CT-e, mas não
podem ser encaminhados por este quadro.

## Situações

- **Aberta:** a carga ainda não tem motorista encaminhado.
- **Encaminhada:** a carga já tem um motorista ou um terceiro definido.
- **Cancelada:** a carga não vai mais ser carregada. Use **Cancelar carga** em vez de excluir,
  para manter o histórico. Uma carga cancelada pode ser reaberta.

## Filtros e exportação

A lista mostra, de início, as cargas com carregamento de hoje em diante, ordenadas pela data.
No botão de filtros é possível escolher outro período, o cliente, a região de origem e a
situação. Os quadros no topo contam as cargas abertas, encaminhadas e canceladas do filtro
escolhido. A lista pode ser exportada em PDF e em Excel; o Excel traz também uma aba com os
caminhões a alocar.

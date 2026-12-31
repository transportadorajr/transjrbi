# Programação de embarques

A tela **Programação de embarques** substitui a planilha de programação: nela ficam as cargas
que precisam ser carregadas, a data de carregamento e o motorista encaminhado para cada uma.
Ela fica no menu **Logística > Programação de embarques** e aparece para quem tem permissão de
Programação de embarques.

A tela tem cinco abas: **Frota agora**, com a posição de cada caminhão e se ele já tem carga,
**Cargas**, com toda a programação, **Encaminhamento**, com as cargas abertas que ainda precisam de
motorista e veículo, **Onde estarão**, com as regiões onde os caminhões vão descarregar, e **Tempos**,
com quanto tempo cada caminhão ficou no embarque e na descarga.

## Frota agora

A aba **Frota agora** mostra onde está cada caminhão da frota e se a próxima carga já foi encaminhada.
Os caminhões **sem carga** aparecem primeiro: antes os que estão sem viagem, depois os que chegam mais
cedo.

Para cada caminhão aparecem:

- o motorista, a placa e o tipo de conjunto;
- a **Posição atual**, com a hora em que o rastreador enviou e se ele está **Andando** ou **Parado**;
- o destino da viagem e a previsão de chegada;
- a situação: **Em viagem**, **Na base** ou **Sem viagem**, e o aviso **Em manutenção** quando há ordem
  de serviço aberta;
- a **Próxima carga**, com o cliente e a data de carregamento, ou **Sem carga** em vermelho.

Quando o caminhão está no cliente, a posição mostra também há quanto tempo, como **Na descarga há 3h20**.

No celular, a próxima carga aparece abaixo da posição, e o destino e a previsão não aparecem.

Os quadros no topo contam os caminhões do filtro escolhido. No botão de filtros dá para buscar por
motorista ou placa e escolher com ou sem carga, a situação, a região e o tipo de conjunto. A lista pode
ser exportada em Excel e se atualiza sozinha a cada 5 minutos.

Para dar uma carga a um caminhão, toque no ícone de caminhão (**Encaminhar carga**). Ele aparece quando
o caminhão está sem carga e o motorista tem cadastro de funcionário. Em viagem, o destino também precisa
estar em uma região cadastrada; sem viagem, o motorista não pode estar de folga, afastado ou de férias.

- Entram os cavalos próprios com rastreador ou em viagem. Terceiros não entram.
- **Na base** conta só quem está na base e sem viagem aberta.
- Sem viagem aberta, o motorista mostrado é o da carga encaminhada ou o da última viagem do caminhão nos
  últimos 60 dias. Se ele já saiu com outro caminhão, aparece **Sem motorista**.
- A região é a do destino da viagem ou, sem viagem, a da cidade onde o caminhão está.
- **Sinal atrasado** quer dizer que o rastreador não envia a posição há mais de 2 horas.
- A carga que já está no caminhão não conta como próxima carga.

## Cadastrar uma carga

1. Abra **Logística > Programação de embarques** e toque em **Nova Carga**.
2. Escolha o **Cliente tomador**, buscando pelo nome, pela cidade ou pelo CNPJ, e preencha a **Data de
   carregamento**, a **Cidade de origem** e a **UF de destino**. A **Cidade de destino** é
   opcional: deixe em branco quando só o estado for conhecido.
3. Preencha o **Número do pedido** quando o cliente exigir, como a Indemil: sem ele a carga não é
   salva. Para os outros clientes o campo é opcional.
4. Se quiser, preencha os campos opcionais:
   - **Data de entrega** e **Horário de entrega**.
   - **Toneladas**, **Eixos** (5, 6, 7 ou 9) e **Carroceria** (sider ou grade baixa). Dá para
     marcar mais de uma opção, por exemplo 5 ou 6 eixos com grade baixa.
   - **Remetente**, a empresa onde o caminhão carrega, e **Destinatário**, a empresa onde ele descarrega.
   - O nome e o telefone/WhatsApp do **contato na descarga**.
   - **Quem fechou a carga** e **Responsável pela carga**.
   - **Observações**, inclusive o local de retirada.
5. Marque **Carga prioritária** para destacar a carga em amarelo na lista.
6. Toque em **Cadastrar Carga**. Não é preciso informar motorista nem placa: a carga fica
   disponível na aba **Encaminhamento**.

A cidade de origem é escolhida entre as cidades cadastradas em **Cadastros > Cidades**. Em uma carga nova,
ela já vem preenchida com a cidade do **Cliente tomador** quando ele costuma carregar nela, ou seja, quando
pelo menos 20% dos CT-es dele saem dessa cidade, ou quando ele ainda não tem CT-e. Nos outros casos o campo
fica em branco. Confira a sugestão e troque a cidade se precisar: a que você escolher não muda quando o tomador
é trocado. Na edição de uma carga, a cidade de origem nunca muda sozinha.

O **Cliente tomador** mostra os clientes dos grupos marcados como **Principal tomador na
programação de embarques**, no cadastro do grupo de clientes. Para incluir outro cliente, marque
o grupo dele.

Arcelor, Gerdau e Usiminas aparecem **por cidade**, como **GERDAU - LONDRINA/PR**, e não por CNPJ. Quando
o cliente tem mais de um CNPJ na mesma cidade, aparece uma opção só, e a carga fica com o CNPJ que tem mais
CT-es. A carga é salva com esse nome. Para mostrar outro cliente assim, marque **Classificar por cidade na
programação de embarques** no cadastro do grupo.

O **Número do pedido** é obrigatório para os clientes dos grupos marcados como **Exige número do
pedido na programação de embarques**, também no cadastro do grupo. Ele aparece abaixo do nome do
cliente na lista, na página da carga, no histórico e no Excel, e não vai na mensagem ao motorista.
Uma carga antiga sem o número continua podendo ser encaminhada, mas pede o número quando for alterada.

**Quem fechou a carga** e **Responsável pela carga** mostram só os funcionários ativos
marcados como **Responsável por cargas na programação de embarques**, no cadastro do funcionário no
RH. Se faltar alguém, marque a opção no cadastro da pessoa; para tirar alguém da lista, desmarque.
As cargas já cadastradas mantêm o nome de quem estava nelas. Enquanto ninguém estiver marcado,
aparecem todos os funcionários ativos da área administrativa.

### Valor do frete

O quadro **Valor do frete** aparece para quem tem a permissão **Valores do frete da carga**.
Escolha a modalidade:

- **Por tonelada (R$/t):** digite o valor por tonelada e o total é calculado pelo peso. Por
  exemplo, 30 t a R$ 100,00 por tonelada dão R$ 3.000,00. Se o peso mudar, o total muda junto.
- **Frete cheio (R$):** digite o valor total. Ele não muda quando o peso é alterado.

O valor aparece na lista de **Cargas**, na aba **Encaminhamento**, na página da carga e na escolha da carga
para um caminhão. No frete por tonelada sem o peso, aparece o valor por tonelada.

Quem não tem a permissão não vê os valores na tela, no histórico, no PDF nem no Excel.

## Alterar ou cancelar uma carga

Para mudar os dados, abra a carga e toque em **Alterar**. Quando um dado já preenchido muda ou é apagado,
aparece o quadro **Motivo da alteração**, e a carga só é salva com o motivo. Vale para todos os campos:
cliente, datas, origem, destino, peso, frete, contato, responsáveis e observações. Trocar o motorista, a
placa do cavalo ou a da carreta, ou remover o encaminhamento, também pede o motivo.

Não pedem motivo: preencher um campo que estava em branco, encaminhar uma carga aberta e reabrir uma carga.

Para cancelar, toque em **Cancelar carga**, escolha o motivo e toque em **Confirmar cancelamento**.

Os motivos são os mesmos para alterar e cancelar:

- **Solicitação do cliente**, **Solicitação da diretoria** e **Solicitação do motorista**;
- **Ajuste de logística**, **Problema mecânico** e **Atraso na descarga anterior**;
- **Alteração de agendamento**, **Erro de programação** e **Falta de veículo da JR**;
- **Outro motivo**, o único em que o campo **Detalhes do motivo** é obrigatório.

O motivo não vai na mensagem ao motorista.

Na lista, a carga que mudou de data mostra quantas vezes foi remarcada, por exemplo **Remarcada 2x**,
e a carga cancelada mostra o motivo abaixo da situação.

## Encaminhar uma carga

1. Abra a aba **Encaminhamento** e toque no ícone de caminhão (**Encaminhar carga**) na linha da
   carga.
2. Confira os dados da carga, o remetente, o destinatário, o valor do frete, o horário de entrega e o contato na descarga.
3. Escolha o **Motorista** e informe a **Placa do cavalo** e, se houver, a **Placa da carreta**. Os campos sugerem
   os veículos da frota própria, mas aceitam outra placa. No rodotrem, informe uma das carretas.
4. Toque em **Salvar encaminhamento**. A carga passa de **Aberta** para **Encaminhada** e os
   dados do cadastro são mantidos.

Para trocar o motorista ou uma placa, abra a carga, toque em **Alterar encaminhamento** e informe o
motivo. Se os três campos ficarem em branco, a carga volta a ficar **Aberta**.

### Motorista terceiro

O terceiro é escolhido no campo **Motorista**, onde aparece com a palavra **terceiro** ao lado do nome. Antes,
cadastre-o no RH:

1. Em **Cargos**, crie uma vez o cargo **MOTORISTA TERCEIRO** com a função **Motoristas terceiros**.
2. Em **Funcionários**, cadastre o motorista com esse cargo.

O motorista terceiro não entra nas pendências do RH, na escala de folgas, na lista de funcionários sem seguro de
vida, em **Caminhões a alocar**, em **Frota agora** nem em **Onde estarão**.

As cargas antigas, com o terceiro escrito em texto, continuam mostrando o nome. Ao alterar o encaminhamento, o
motorista escolhido entra no lugar do texto, que fica no histórico.

## Ordem de carregamento

Na página da carga, toque em **Ordem de carregamento** para abrir um PDF pronto para imprimir ou enviar.
No celular, o botão mostra só o ícone de PDF.

A ordem traz o cliente, o número do pedido, as datas, o peso, o remetente e a origem, o destinatário e o
destino, o contato na descarga, o motorista com o CPF, as placas do cavalo e da carreta, os eixos, a carroceria e as observações.
No fim ficam os espaços para assinatura.

- A **Chegada**, a **Saída**, o **Peso carregado** e a **Nota fiscal** são preenchidos à mão. A **Placa da
  carreta** também, quando não foi informada no encaminhamento.
- Uma carga ainda aberta também gera a ordem, com linhas em branco para o motorista, o CPF e as placas.
- Em uma carga antiga, com o terceiro escrito em texto, aparece esse texto.
- O valor do frete, quem fechou a carga e o responsável nunca aparecem. As **Observações** saem como
  foram escritas, então não escreva valores nelas.
- Uma carga cancelada não gera a ordem.

## Aviso ao motorista

O motorista da frota recebe uma mensagem no WhatsApp, enviada pelo número do Copiloto JR, quando:

- a carga é encaminhada para ele, ou passa para outro motorista;
- muda um dado da carga: cliente, datas, horário, remetente, origem, destinatário, destino,
  contato na descarga, toneladas, placa do cavalo, placa da carreta ou observações;
- a carga é cancelada ou reaberta.

A mensagem mostra o que mudou e os dados atuais da carga. O valor do frete, quem fechou a carga e o
responsável nunca são enviados. As **Observações** vão na mensagem, então não escreva valores nelas.

Para receber, o motorista precisa de um contato ativo no **Copiloto JR**, ligado ao cadastro dele.
Quando falta o contato ou o WhatsApp está desconectado, a página da carga mostra um alerta,
inclusive se ela foi cancelada: avise por outro meio. Um
motorista terceiro só recebe a mensagem se também tiver um contato no Copiloto JR, e a página
da carga dele não mostra o alerta. Uma carga já entregue também não gera aviso; sem data de entrega, os avisos
param três dias depois do carregamento.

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
computador, a coluna **Posição atual** mostra a cidade onde o caminhão está, quantos quilômetros
faltam até o destino e a data e a hora em que o rastreador enviou essa posição.

- Quando o caminhão está dentro da área da base cadastrada no rastreamento, a posição começa com
  **Na base**.
- Para ver o endereço completo, passe o mouse sobre a cidade.
- Confira a hora da posição: quando o rastreador fica sem sinal, a posição pode ser de horas
  atrás.
- A previsão vem pronta do rastreamento, não é calculada por um mapa do sistema.
- A previsão só existe quando a viagem tem uma solicitação de monitoramento (SM) aberta no
  rastreamento. Sem ela, aparece **Sem previsão**.
- A previsão e a posição são buscadas no rastreamento a cada 15 minutos.
- Os caminhões com previsão aparecem primeiro, do que chega antes para o que chega depois.

Ao encaminhar uma carga, as cargas com carregamento antes da chegada prevista aparecem com o
aviso **antes da chegada**. Elas ainda podem ser escolhidas, porque a previsão pode mudar.

A região é a escolhida no filtro **Região de origem**. Sem filtro, o quadro usa as regiões das
cidades marcadas como base em **Cadastros > Cidades**.

Para dar uma carga a um caminhão, toque no ícone de caminhão (**Encaminhar carga**) na linha do
motorista. Aparecem só as cargas abertas da região, com carregamento de hoje em diante. Escolha a carga, confira a **Placa do cavalo**, informe a **Placa da carreta**, se houver, e toque em **Encaminhar**: a
carga passa para **Encaminhada** e o motorista deixa de contar em **Caminhões a alocar**.

Motoristas em viagem que não têm cadastro de funcionário aparecem com o nome do CT-e, mas não
podem ser encaminhados por este quadro.

## Onde estarão os caminhões

A aba **Onde estarão** mostra em quais regiões os caminhões da frota vão descarregar, para buscar
carga de volta com antecedência. Por exemplo: 5 rodotrens chegando no Rio de Janeiro na quarta-feira.

Cada região tem um cartão com:

- a quantidade de caminhões que chegam no período, por tipo de conjunto e por dia;
- quantos estão **sem carga de volta**;
- quantos vão para a região, mas estão **sem previsão**;
- as **cargas abertas** que saem da região. Toque nelas para abrir o Encaminhamento já filtrado.

Toque no cartão para ver só os caminhões da região na lista abaixo. Para voltar, toque em **Ver todas
as regiões**. O período começa em hoje e vai até seis dias à frente; no botão de filtros dá para
escolher outro, de até 31 dias, a região e o tipo de conjunto. Toque em **Motorista** ou
**Previsão**, no topo da lista, para mudar a ordem. A lista pode ser exportada em Excel.

### De onde vêm os dados

- Entram as cargas encaminhadas a um motorista da frota e as viagens abertas (MDF-e). Quando a carga
  e a viagem são a mesma, o caminhão conta uma vez. Terceiros não entram.
- A previsão é a **Data de entrega** da carga ou a chegada calculada pelo rastreamento. Quando existem
  as duas, vale a mais tarde.
- Uma entrega que já passou da data aparece no dia de hoje, marcada como **Atrasada**.
- Sem nenhuma das duas datas, o caminhão vai para o quadro **Sem previsão**. Por isso, preencha a
  **Data de entrega** ao cadastrar a carga.
- A **carga de volta** é a próxima carga encaminhada ao mesmo motorista, com carregamento a partir da
  entrega.
- Uma carga só com a UF de destino aparece como **cidade não informada**.

## Situações

- **Aberta:** a carga ainda não tem motorista encaminhado.
- **Encaminhada:** a carga já tem um motorista definido, da frota ou terceiro.
- **Cancelada:** a carga não vai mais ser carregada. Uma carga não é excluída, para manter
  o histórico, e uma carga cancelada pode ser reaberta.

## Histórico da carga

A página da carga mostra quem a cadastrou e, no quadro **Histórico de Alterações**, cada alteração com data,
hora, usuário, campo, valor anterior e valor novo. Encaminhamentos, cancelamentos e reaberturas
também ficam registrados. A coluna **Motivo** mostra por que a carga mudou ou foi cancelada; as
mudanças feitas antes de o motivo ser pedido aparecem sem ele. Ninguém consegue editar ou apagar o
histórico, que continua disponível nas cargas canceladas. O histórico começa em 28/12/2026: alterações anteriores não aparecem.

## Filtros e exportação

A lista mostra, de início, as cargas com carregamento de hoje em diante, ordenadas pela data.
No botão de filtros é possível escolher outro período, o cliente, o número do pedido, a região de origem, quem
fechou a carga, o responsável e a situação. Os quadros no topo contam as cargas abertas, encaminhadas e canceladas do filtro
escolhido. A lista pode ser exportada em PDF e em Excel; o Excel traz também uma aba com os
caminhões a alocar.

## Tempos

A aba **Tempos** mostra quanto tempo cada caminhão ficou no **Embarque** e na **Descarga**, da chegada à
saída, contando fila e pernoite no local. Os quadros no topo mostram o tempo médio de cada um, só com as
paradas já encerradas.

O sistema acompanha o rastreador e descobre o cliente pelo remetente e pelo destinatário do CT-e. A
chegada na descarga considera sempre o endereço do destinatário da nota fiscal, como está no cadastro do
Atua, mesmo quando o CT-e traz outra cidade de destino. Quando o destinatário fica no exterior
ou está sem cidade ou estado no cadastro, vale a cidade de destino do CT-e.

A coluna **Precisão** diz quanto confiar em cada tempo:

- **No endereço**: o caminhão parou a até 2 km do endereço do cliente.
- **Aproximado (cidade)**: ele não foi visto no endereço, e o tempo é o da parada mais longa na cidade.
- **Ajuste manual**: alguém da equipe incluiu ou corrigiu o tempo. O nome da pessoa aparece junto.

A lista abre com os últimos 30 dias. No botão de filtros dá para mudar o período e escolher cliente, placa
e tipo, e a lista pode ser exportada em Excel.

Para corrigir um tempo já encerrado, toque no lápis (**Ajustar**). Para incluir um que não apareceu, toque
em **Incluir tempo**. O rastreador não altera o que foi ajustado.

- A posição chega a cada 15 minutos, então a chegada e a saída podem variar cerca de 15 minutos.
- Paradas com menos de 30 minutos e as feitas na base não contam.
- Quando o caminhão muda de lugar dentro do mesmo cliente, da fila para a doca por exemplo, o tempo é um só,
  se ele voltar a parar em até 2 horas. Em paradas aproximadas pela cidade, isso não acontece.
- No embarque, o CT-e costuma sair só depois da carga. Até lá, o sistema usa a cidade de origem da carga
  encaminhada.
- Só entram os cavalos próprios com rastreador, a partir da data em que a aba foi lançada.

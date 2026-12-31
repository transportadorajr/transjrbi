# Copiloto JR

O **Copiloto JR** é o assistente da empresa no WhatsApp. Ele responde, a qualquer hora, perguntas
sobre viagens, próximas cargas, manutenção e dúvidas do dia a dia. Só os contatos cadastrados e ativos
recebem dados da operação.

Quem cuida do Copiloto usa o menu **Copiloto JR**, no endereço **app**. Cada tela tem a sua própria
permissão:

- **Números do WhatsApp:** cadastra os números da empresa, um por setor, e conecta cada um.
- **Contatos:** define quem pode usar o Copiloto.
- **Perguntas frequentes:** guarda as respostas para as dúvidas do dia a dia.
- **Métricas:** mostra quanto o Copiloto é usado e o que ele não conseguiu responder.

Para ler as mensagens trocadas, veja [Conversas do WhatsApp](/conversas-do-whatsapp).

## O que perguntar

Basta mandar uma mensagem para o número do Copiloto, como em uma conversa normal.

- **Viagens, manifestos e CT-es:** "Quais foram as minhas últimas viagens?" ou "Qual é o destino do
  CT-e 12345?".
- **Manutenção:** "Quando é a próxima preventiva do ABC1D23?" ou "Tem ordem de serviço aberta para o
  meu caminhão?".
- **Próxima carga:** "Qual é a minha próxima carga?" ou "Tem carga para mim amanhã?". A resposta vem da
  [Programação de embarques](/programacao-de-embarques).
- **Dúvidas do dia a dia:** "Como envio o comprovante de entrega?". A resposta vem das perguntas
  frequentes cadastradas pela empresa.
- **Falar com uma pessoa:** escreva **atendente**. O Copiloto avisa os contatos administrativos, que
  respondem direto no WhatsApp de quem pediu.

O motorista não precisa informar a placa. Sem o número do CT-e ou do manifesto, o Copiloto procura só as
viagens dos últimos 30 dias e detalha até as 10 mais recentes. Para uma viagem mais antiga, informe o
número.

O contato administrativo precisa informar a placa ou o número do CT-e ou do manifesto. Para
manutenção e próxima carga, precisa informar a placa, a não ser que tenha uma **Placa padrão** no cadastro.

A pergunta pode ser por texto, áudio ou foto, como a foto de um CT-e. O Copiloto não lê vídeos,
documentos, contatos nem localização.

## O que o Copiloto não faz

- Não informa valores em dinheiro.
- Não mostra a um motorista os dados de outro motorista.
- Não aceita nem recusa uma carga: isso continua com a programação.
- Não responde sobre assuntos fora do trabalho da empresa.

Os dados de viagens vêm da última atualização do Atua. Uma viagem lançada há pouco pode ainda não
aparecer.

A próxima carga só aparece depois de **encaminhada** ao motorista na Programação de embarques. A carga que
já está no caminhão e as cargas de terceiros não aparecem.

## Como cadastrar contatos

1. Abra **Copiloto JR > Contatos** e toque em **Novo Contato**.
2. Informe o nome e o telefone com DDD.
3. Escolha o **Perfil**:
   - **Motorista:** vê só os próprios dados.
   - **Administrativo:** consulta os dados de toda a empresa e recebe os pedidos de atendente.
4. Escolha o **Funcionário** ou o **Motorista**. No perfil Motorista, o motorista é obrigatório, a não
   ser que o funcionário escolhido já tenha um motorista vinculado.
5. Se quiser, informe a **Placa padrão**, usada quando a pessoa pergunta sem dizer a placa.
6. Toque em **Cadastrar Contato**.

Confira o telefone antes de salvar: quem estiver com esse número recebe os dados do contato.

Mantenha pelo menos dois contatos administrativos ativos. Sem nenhum, o Copiloto não tem a quem avisar
quando alguém pede um atendente. Com um só, os pedidos dele mesmo não chegam a ninguém.

### Como tirar o acesso de uma pessoa

Na lista de contatos, abra as opções da pessoa e toque em **Inativar**. Ela deixa de receber dados na
hora. Um contato ligado a um funcionário também perde o acesso quando o funcionário é desativado, e volta
a ter quando ele é reativado.

## Como cadastrar perguntas frequentes

1. Abra **Copiloto JR > Perguntas frequentes** e toque em **Nova Pergunta**.
2. Em **Pergunta**, escreva como a pessoa perguntaria, com as palavras que ela usa.
3. Em **Resposta**, escreva um texto curto e completo. Acima de 500 caracteres, ele pode chegar dividido
   em mais de uma mensagem.
4. Se quiser, escolha uma **Categoria** para organizar a lista.
5. Toque em **Cadastrar Pergunta**.

Qualquer contato ativo, motorista ou administrativo, pode receber essas respostas. Não cadastre senhas,
valores nem informações restritas.

Para saber o que falta cadastrar, abra **Copiloto JR > Métricas** e veja **Dúvidas mais comuns**. O
número de vezes **sem resposta** mostra o que as pessoas perguntaram e o Copiloto não encontrou. No
celular, ele aparece embaixo de cada dúvida.

## Números do WhatsApp

Em **Copiloto JR > Números do WhatsApp** ficam os números da empresa, um por setor. A lista mostra quem responde e a
situação de cada um. A permissão desta tela aparece como **Conexão do Copiloto**.

Cada número tem um modo, no campo **Quem responde**:

- **Só equipe:** o sistema só guarda as mensagens recebidas. As pessoas do setor respondem pelo próprio WhatsApp.
- **Copiloto:** o Copiloto JR responde às mensagens.

### Como cadastrar um número

1. Toque em **Novo Número**.
2. Informe o **Setor**, como Financeiro, e escolha **Quem responde**.
3. Deixe o **Nome da instância** e o **Token da instância** em branco, a não ser que o time de suporte peça.
4. Toque em **Cadastrar Número**.
5. Na lista, abra a **Conexão** do número e leia o QR Code.

Por enquanto, deixe só um número no modo **Copiloto**. Avise as pessoas do setor antes de conectar: quem tem a
permissão **Conversas do WhatsApp** consegue ler as mensagens recebidas por todos os números.

### Número padrão

O número marcado como **Padrão** envia o aviso de carga ao motorista e o pedido de atendente. Ele não pode ser desativado
nem passar para **Só equipe**. Para isso, escolha antes outro número ativo, no modo **Copiloto**, e use **Tornar padrão**.

### Como desativar um número

Na lista, abra as opções do número e toque em **Desativar**. A sessão do WhatsApp é encerrada e as mensagens já recebidas
são mantidas. Para voltar a usar, toque em **Ativar** e leia um novo QR Code.

## Como conectar ou reconectar um número

Abra **Copiloto JR > Números do WhatsApp**, toque na **Conexão** do número e veja a situação:

- **Conectado:** está tudo certo.
- **Reconectando:** a conexão caiu e está voltando sozinha. Aguarde, sem ler o QR Code.
- **Desconectado:** é preciso ler um novo QR Code. Siga os passos abaixo.
- **Aguardando leitura:** o QR Code já foi gerado. Alguém com permissão para alterar a conexão precisa
  fazer a leitura.
- **Conexão indisponível:** o sistema não conseguiu consultar a conexão. Aguarde alguns minutos e toque em
  **Verificar novamente**. Se continuar, fale com o time de suporte.
- **Não configurada:** falta preencher a integração. Veja [Integrações](/integracoes).

Para ler o QR Code, tenha em mãos o celular com o número que será conectado:

1. Toque em **Gerar QR Code**.
2. No celular, abra o WhatsApp, toque em **Aparelhos conectados** e depois em **Conectar um aparelho**.
3. Aponte a câmera para o código na tela.
4. Espere a situação mudar para **Conectado**.

Se aparecer **O QR Code expirou**, toque em **Gerar novo código**.

O QR Code dá acesso ao WhatsApp da empresa. Nunca tire foto nem envie o código para outra pessoa.

O botão **Desconectar** faz o número parar de receber e enviar mensagens pelo sistema até que um novo QR Code
seja lido. Use-o só quando quiser parar o número ou trocar o celular.

## Problemas comuns

- **"Este número ainda não está liberado":** o telefone não está cadastrado, o contato está inativo ou o
  funcionário ligado a ele foi desativado. Confira o cadastro em **Contatos**. Esse aviso chega no máximo
  uma vez a cada 24 horas.
- **"Recebi muitas mensagens seguidas":** o limite é de 10 mensagens por minuto. Espere um minuto e mande de
  novo.
- **"Você chegou ao limite de mensagens de hoje":** o limite é de 100 mensagens por dia. O Copiloto volta a
  responder no dia seguinte.
- **O Copiloto não encontrou a viagem:** confira a placa ou o número. Se a viagem tem mais de 30 dias, pergunte
  pelo número do CT-e ou do manifesto. O motorista só encontra as viagens dele.
- **O Copiloto não encontrou a próxima carga:** veja se ela já foi encaminhada na Programação de embarques e se
  o contato está ligado ao funcionário ou ao motorista certo.
- **O Copiloto não responde ninguém:** veja se o número está **Conectado** e se a integração com a OpenAI
  está configurada em [Integrações](/integracoes).

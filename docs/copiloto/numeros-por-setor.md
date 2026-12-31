# Vários números de WhatsApp por setor: plano

Plano para conectar pelo menos 5 números da empresa ao JR BI, um por setor. Definido em 2026-12-30.
Situação: entregas 1.1 e 1.2 e os itens 1 a 5 da etapa 2 desenvolvidos, ainda sem deploy. Faltam o item 6 da etapa 2
e a etapa 3.

## 1. O que foi definido

- A quantidade de números não é fixa no código: incluir mais um é só cadastro e QR Code.
- As equipes respondem pelo **próprio WhatsApp** (celular ou WhatsApp Web). A tela de conversas continua só
  de leitura.
- São números **da empresa, por setor**. Os números pessoais dos usuários continuam fora (decisão 2.14 de
  [decisoes.md](decisoes.md)).

Cada número tem um modo:

| Modo | Quem responde | O que o JR BI faz |
| --- | --- | --- |
| Copiloto | A IA | Guarda as mensagens e responde, como hoje |
| Só equipe | As pessoas do setor | Só guarda as mensagens. Não responde, não transcreve áudio e não chama a IA |

Um número novo nasce em **Só equipe**, para a IA nunca responder a um cliente por engano.

## 2. Como fica o modelo

- **`Evolution::Account`** continua sendo uma por empresa, só com o acesso ao servidor (`url`, `api_key`).
- **`Evolution::Instance`** (tabela nova, `evolution_instances`) é cada número: nome do setor,
  `instance_name` único por empresa, modo (`mode_type`), `activated_at`, os tokens criptografados e as colunas de
  conexão e de saúde que hoje estão na conta.
- **Número padrão:** um por empresa, sempre no modo Copiloto. Envia o que não é resposta: o aviso de carga ao
  motorista e o pedido de atendente.
- **`Whatsapp::Message`** ganha o número (`evolution_instance_id`, nulo no histórico do river-whatsapp) e a origem
  da mensagem enviada (`origin_type`: sistema ou aparelho).
- **Acesso por número:** tabela que liga o usuário aos números cujas conversas ele pode ler. O proprietário lê
  todos.

## 3. Etapas

### Etapa 1: base, sem mudança visível

São duas entregas, porque duas versões do sistema atendem juntas durante o deploy.

**Entrega 1.1**

1. Criar `evolution_instances` e copiar para ela o número atual, com os mesmos tokens, como padrão e no modo
   Copiloto. A instância na Evolution não muda, então o QR Code não precisa ser lido de novo.
2. Adicionar o número e a origem às mensagens e preencher as da Evolution já gravadas com o número atual.
3. Fazer `Whatsapp::Adapter`, `Evolution::Client` e `Evolution::InstancesClient` receberem o número em vez da
   empresa.
4. O webhook acha o número pelo `instance` e pelo token, e leva o id dele até `Whatsapp::ReceiveMessageJob`.
5. A resposta, o "digitando" e a leitura de áudio e foto usam o número da mensagem recebida.
6. Chamar `Copilot::AnswerMessageJob` só para um número no modo Copiloto.
7. Verificar a conexão, a saúde e os alertas do Discord por número, com o nome do setor no alerta.
8. Criar o índice único de mensagens com o número, mantendo o atual.

Os jobs aceitam os argumentos da versão anterior: sem o número, vale o padrão, e `Evolution::CheckReconnectionJob` ainda
aceita a conta. O deploy troca o container `jobs` só depois do `web`, então a versão antiga também recebe jobs da nova:
por isso `Evolution::UpdateConnectionJob` continua recebendo a conta, com o id do número dentro dos dados.

Nessa janela, uma queda ou volta da conexão pode ficar só na conta antiga. A verificação de saúde corrige o número em até
5 minutos.

**Entrega 1.2, em um deploy seguinte**

- Preencher as mensagens gravadas pela versão antiga durante o deploy.
- Incluir o número na busca de `Whatsapp::Adapter#receive_message` e remover o índice único antigo.
- Passar `Evolution::UpdateConnectionJob` a receber o número e deixar de aceitar a conta em `CheckReconnectionJob`.
- Ignorar as colunas da instância na conta, que são apagadas em um terceiro deploy.

As duas entregas precisam ir em **deploys separados**. Se forem juntas, a versão atual de produção grava mensagens sem o
número durante a troca, já sem o índice antigo, e uma mensagem repetida pela Evolution pode ser respondida duas vezes.

`Evolution::UpdateConnectionJob` ainda aceita a conta e o `instanceId` continua nos dados do evento, porque a 1.1 e a 1.2
trocam jobs entre si durante o deploy.

O segundo número só pode ser conectado depois da entrega 1.2: a versão antiga responderia com a IA em
qualquer número.

**Limpeza, em um terceiro deploy**

- Apagar as colunas da instância em `evolution_accounts` e o `ignored_columns` da conta.
- Fazer `Evolution::UpdateConnectionJob` receber só o número e tirar o `instanceId` do evento de conexão.

**Pronto quando:** o número atual funciona como antes, sem novo QR Code, e os testes cobrem dois números na mesma
empresa.

### Etapa 2: cadastro e conexão

1. Tela **Números do WhatsApp**, no host `app`: setor, modo e situação, com paginação e ações.
2. QR Code, reconexão e desconexão de cada número, com as regras da tela atual: só quem pode alterar vê o código, e
   ele não é gravado.
3. Desativar um número encerra a sessão e mantém as mensagens. Um número com histórico não é excluído.
4. O número padrão não pode ser desativado nem passar para **Só equipe**: antes é preciso escolher outro.
5. A tela de integração da Evolution fica só com a URL e a chave, e mantém o aviso de uso exigido pela licença.
6. O Copiloto ignora mensagens vindas de outro número da própria empresa, para dois números com IA não
   conversarem entre si. Para isso, o telefone conectado é guardado na instância.

Os itens 1 a 5 foram desenvolvidos. A tela usa a permissão que já existia, "Conexão do Copiloto" (`copilot_connection`), e o
endereço antigo da conexão leva para a lista. Enquanto o item 6 não for feito, só um número deve ficar no modo Copiloto.

Até a etapa 3, quem lê as **Conversas do WhatsApp** vê as conversas de todos os números, sem separação por setor.

**Pronto quando:** um segundo número conecta e cai sem afetar o primeiro.

### Etapa 3: conversas por setor

1. **Gravar o que a equipe responde pelo aparelho.** Hoje `Evolution::ReceivedMessage#private_conversation?`
   descarta toda mensagem `fromMe`. Ela passa a ser gravada como enviada, com origem `aparelho`.
2. **Não duplicar o que o sistema envia.** O evento de uma mensagem do sistema pode chegar antes de o id dela ser
   salvo, então a gravação precisa conferir o número e o `external_id` dos dois lados.
3. Ajustar as validações: uma enviada pelo aparelho pode ser áudio ou foto, sem texto, ou não ter telefone visível.
4. Agrupar por número e contato. A mesma pessoa falando com dois setores são duas conversas.
5. Filtrar por número e mostrar o setor na lista e na conversa.
6. Aplicar o acesso por número na lista, na busca, na abertura por id e nas mensagens anteriores. Quem já lê as
   conversas recebe acesso só ao número atual.
7. Incluir o setor no arquivo mensal (`Whatsapp::BuildArchiveCommand`).

**Pronto quando:** um usuário do RH não encontra uma conversa do financeiro nem pela URL, e a conversa mostra os dois
lados sem repetição.

## 4. O que não entra

- Responder pelo JR BI, distribuir ou transferir conversas entre atendentes.
- Ouvir áudios ou ver fotos dos setores na tela: aparece só o tipo da mensagem, porque o arquivo não é guardado.
- Trazer as conversas anteriores à conexão de cada número.
- Grupos, status e canais, que continuam ignorados.

## 5. Riscos

| Risco | Como tratar |
| --- | --- |
| Bloqueio pela Meta, porque a conexão não é a API oficial | Chip da empresa, um por setor. O número principal da empresa fica por último, ou de fora |
| Memória da Evolution (limite atual de 1 GB e 1 CPU) | Medir com `docker stats` antes e depois de cada número e só então ajustar o limite |
| Um só container: se ele cair, caem todos os números no JR BI | O celular e o WhatsApp Web continuam funcionando. Um único alerta por queda do container, em vez de um por número |
| Fila compartilhada: 5 tarefas por vez, no valor padrão | Acompanhar a espera da fila e, se preciso, aumentar `GOOD_JOB_MAX_THREADS` |
| Conversas de clientes e funcionários guardadas por 180 dias (LGPD) | Avisar as equipes antes de conectar e confirmar com o Jurídico / RH |

## 6. A confirmar na homologação

São comportamentos da Evolution `v2.3.8` que não dá para garantir só pelo nosso código:

- se `MESSAGES_UPSERT` chega para o que a equipe envia pelo celular e pelo WhatsApp Web;
- se o mesmo evento também chega para o que o sistema envia pela API;
- se o telefone conectado vem no campo `wuid` do evento de conexão, como nos exemplos dos nossos testes;
- o que chega depois de uma reconexão, para não repetir nem perder mensagens;
- o consumo de memória de cada número.

## 7. Ordem para conectar

1. Número atual, já migrado (Copiloto).
2. Um setor de pouco movimento, em **Só equipe**, por uma semana.
3. Os demais, um por vez, conferindo memória, alertas e fila entre um e outro.

## 8. Pendências

| Pendência | Quem decide | Trava |
| --- | --- | --- |
| Lista dos setores, com chip, modo e responsável | Operação | Conectar os números |
| Quem lê as conversas de cada setor | Diretoria | Etapa 3 |
| Aviso às equipes e retenção de 180 dias para os setores | Jurídico / RH | Conectar os números |

Nenhuma delas impede começar a etapa 1.

## 9. Documentação de cada entrega

Atualizar o `AGENTS.md`, o [infra.md](infra.md), a decisão 2.14, as páginas de `docs/usuarios/` afetadas
(`02-integracoes.md`, `06-conversas-do-whatsapp.md`, `07-copiloto-jr.md`) e o changelog.

# Copiloto JR no WhatsApp: decisões

Registro das decisões que precisam estar fechadas antes do desenvolvimento do Copiloto JR. Cada
uma traz a recomendação, a situação e quem decide. O plano completo, com as fases e as etapas,
está no documento "Plano de desenvolvimento: Copiloto JR no WhatsApp"
(https://claude.ai/artifact/ETj8UfjUSAwd35CiYtWxVb).

O guia para subir, atualizar e restaurar a Evolution está em [infra.md](infra.md). Os casos de teste e o
roteiro do piloto estão em [homologacao.md](homologacao.md).

Situações possíveis: **Decidido**, **Pendente** (aguardando quem decide) e **Adiado** (fora da
primeira entrega, de propósito).

---

## 1. Resumo

| Decisão | Situação | Quem decide |
| --- | --- | --- |
| Integração com IA | Decidido em 2026-12-22: OpenAI, modelo `gpt-6-luna` | Diretoria |
| Número que envia as mensagens geradas pela IA | Decidido em 2026-12-22: o conectado por QR Code na Evolution | Diretoria |
| Versão da Evolution | Decidido em 2026-12-18: `v2.3.8` | Desenvolvimento, com aval da diretoria |
| Chips de produção e de homologação | Pendente | Administrativo |
| Perfis e usuários iniciais | Pendente | Operação |
| Prazo de retenção (LGPD) | Pendente de confirmação (limpeza já ativa com 180 dias) | Jurídico / RH |
| Fonte da próxima carga | Pendente | Operação |
| Subdomínio do manager da Evolution | Decidido em 2026-12-18: `whatsapp.<APP_DOMAIN>` | Desenvolvimento |
| Onde ficam as chaves da Evolution | Decidido em 2026-12-18 | Desenvolvimento |
| Recursos do servidor | Decidido em 2026-12-18: o VPS atual comporta | Desenvolvimento |
| Canal do "falar com atendente" | Decidido em 2026-12-23: WhatsApp, para os contatos administrativos | Desenvolvimento |
| Patamar de acerto da homologação | Decidido em 2026-12-23: 90%, com zero vazamento | Desenvolvimento |
| Números dos usuários no river-whatsapp | Pendente (recomendação: descontinuar) | Diretoria |
| Backup do servidor | Pendente, em discussão em card próprio | Desenvolvimento + diretoria |

## 2. Decisões

### 2.1 Integração com IA: decidido em 2026-12-22, OpenAI

O provedor é a **OpenAI**, pela gem oficial `openai` (Responses API). A decisão anterior, de
2026-12-18, adiava a IA até a escolha do número (2.2), que também foi resolvida.

- **Modelo:** `gpt-6-luna`, o mais barato da linha. Ele é um campo da integração, então dá para trocar
  por um modelo maior sem deploy se a homologação mostrar que as respostas não bastam.
- **Chave:** fica no `OpenAi::Account` de cada tenant, criptografada e editada no menu
  Integrações, pela mesma regra da Evolution (2.9). Não vai para as credentials nem para o `.env`.
- **Privacidade:** as chamadas usam `store: false`, então pedimos à OpenAI que não guarde as
  conversas. O histórico fica no JR BI e é reenviado a cada chamada. O texto das conversas aparece nas
  requisições HTTP do admin por 30 dias.
- **Falta fazer:** definir o limite mensal de gasto no painel da OpenAI e avisar os usuários de que o
  texto, os áudios e as fotos são enviados ao provedor (2.6).

- **Áudio e foto:** lidos desde a primeira entrega, a pedido da operação, porque a maioria das mensagens
  chega em áudio. O áudio é transcrito pelo `gpt-transcribe` e a foto é lida pelo próprio `gpt-6-luna`. O
  arquivo não é guardado no JR BI, só a transcrição.

O orquestrador (etapa 14) responde pelo Copiloto assim que o tenant tem a chave da OpenAI. A
ferramenta de próxima carga (etapa 13) continua esperando a decisão 2.7.

### 2.2 Número que envia as mensagens da IA: decidido em 2026-12-22

As respostas da IA saem do número conectado por QR Code na instância da Evolution, na tela de conexão
do Copiloto JR. Qual chip será usado em produção continua na decisão 2.4.

### 2.3 Versão da Evolution: decidido em 2026-12-18, `v2.3.8`

Decisão: imagem `evoapicloud/evolution-api:v2.3.8`, publicada em 2026-11-23, sempre com a
tag fixa (nunca `latest`).

- A linha 2.3.x não exige ativação de licença.
- **Correção ao plano:** a 2.3.x envia telemetria por padrão (`TELEMETRY_ENABLED=true` no
  `.env.example` oficial). No nosso servidor ela fica desligada com `TELEMETRY_ENABLED=false`.
- A 2.4.0 traz uma mudança que quebra a instalação: sem ativar a licença, os endpoints de negócio
  respondem 503 (`LICENSE_REQUIRED`). A ativação envia os dados do operador ao fornecedor e exige
  avisar os administradores de que o sistema usa a Evolution. Em 2026-12-18 a 2.4.0 ainda está em
  versão candidata (`2.4.0-rc3`), que o próprio fornecedor indica só para validação.
- Só migrar para a 2.4.x se precisarmos de algo que só ela tenha, e com aval da diretoria para a
  licença.

### 2.4 Chips de produção e de homologação: pendente

Recomendação: um chip novo só para o bot (nunca o número principal) e um segundo chip para
homologação. Os números não são escritos neste repositório: aqui fica só quem guarda cada chip.

| Chip | Uso | Quem guarda |
| --- | --- | --- |
| Produção | Número do Copiloto | a definir |
| Homologação | Testes antes de cada atualização e do piloto | a definir |

### 2.5 Perfis e usuários iniciais: pendente

Recomendação do plano: dois perfis, **motorista** (vê só os próprios dados) e **administrativo**.
Falta a operação dizer quem usa no início (só motoristas, só administrativo ou ambos) e a lista de
pessoas do piloto (3 a 5). Os nomes e telefones são cadastrados no sistema, não neste documento.

### 2.6 Prazo de retenção (LGPD): 180 dias, pendente de confirmação

As conversas são guardadas por 180 dias e apagadas depois por uma limpeza diária, às 3h55. O Jurídico / RH
ainda precisa confirmar o prazo; como as mensagens mais antigas são de dezembro de 2026, nada é apagado
antes de junho de 2027, e até lá dá para trocá-lo sem perda.

- **O que é apagado:** as mensagens recebidas e enviadas pela Evolution, inclusive as de números sem cadastro,
  com a transcrição e o consumo da IA, e as conversas que ficam sem mensagens. A exclusão não pode ser desfeita.
- **O que fica:** os contatos, as perguntas frequentes e as mensagens do número de cada usuário
  (river-whatsapp).
- **Métricas:** passam a cobrir só os últimos 180 dias.
- **Resumo:** o de um contato que continua conversando passa de uma conversa para a outra e pode citar um
  assunto mais antigo.
- **Falta fazer:** o banco da Evolution guarda a própria cópia das mensagens, que esta limpeza não alcança. Os
  backups feitos à mão também guardam conversas e precisam ser descartados no mesmo prazo.

Antes de liberar, os usuários recebem o aviso de que as conversas são registradas e, quando houver IA, de
que o texto, os áudios e as fotos são enviados ao provedor.

### 2.7 Fonte da próxima carga: pendente

O JR BI só tem os manifestos (MDF-e) já emitidos, ou seja, depois que a carga sai. A operação
precisa dizer de onde vem a programação de cargas (Atua, planilha ou outro sistema). Sem essa
fonte, a consulta de "próxima carga" não tem de onde ler.

### 2.8 Subdomínio do manager: decidido em 2026-12-18, `whatsapp.<APP_DOMAIN>`

O manager da Evolution fica num subdomínio próprio, com HTTPS emitido pelo Traefik. Em
2026-12-21 a restrição por IP (`ipAllowList`) foi retirada: o acesso não será controlado por
faixas de IP, e o host fica protegido pela chave global da Evolution (`apikey`). Como o manager
chama a API pelo navegador, o host inteiro é publicado; fora dele a API não é publicada, e o JR BI
fala com ela pela rede interna do Docker. Precisa de um registro DNS novo apontando para o VPS.

### 2.9 Onde ficam as chaves da Evolution: decidido em 2026-12-18

As chaves que o JR BI usa para falar com a Evolution ficam numa **integração nova**, o
`Evolution::Account` de cada tenant, editado num **submenu próprio do menu Integrações**. Os segredos são criptografados e nunca aparecem de volta na tela. A
regra está no `AGENTS.md`.

Isso corrige o plano, que previa as chaves em `Rails.application.credentials.evolution` e o
provedor em `credentials.whatsapp.provider`: o `AGENTS.md` proíbe ler o acesso de uma integração
das credentials ou de variáveis de ambiente.

A única cópia fora da conta é a `AUTHENTICATION_API_KEY` do próprio container da Evolution, que o
`deploy/compose.yaml` lê da variável `EVOLUTION_API_KEY` do `.env` do VPS, porque o servidor
precisa dela para subir.

### 2.10 Recursos do servidor: o VPS atual comporta

Medição feita em 2026-12-18, com o VPS no ar havia 55 dias:

| Recurso | Total | Em uso | Livre |
| --- | --- | --- | --- |
| Memória | 7,7 GiB | 1,8 GiB | 5,9 GiB disponíveis |
| Swap | nenhum | | |
| CPU | 2 vCPUs | carga média 0,02 / 0,09 / 0,09 | |
| Disco (`/`) | 96 GB | 28 GB (29%) | 69 GB |

Memória por container no momento da medição:

| Container | Memória |
| --- | --- |
| `db` (Postgres do JR BI) | 456 MiB |
| `jobs` (GoodJob) | 337 MiB |
| `web` | 315 MiB |
| `traefik` | 93 MiB |
| `xlsx` | 1 MiB |
| **Total** | **cerca de 1,2 GiB** |

Conclusão:

- Evolution, Postgres e Redis próprios somam de 1 a 1,5 GiB pela estimativa do plano. Somando o
  segundo `web` que roda durante cada deploy (cerca de 315 MiB), o pico fica perto de 3 GiB dos
  7,7 GiB. Não é preciso subir o plano do servidor.
- A CPU está ociosa e o disco tem folga para o banco e as sessões da Evolution.
- Mesmo com folga, cada serviço novo entra com limite de memória e CPU no compose, para que um
  problema na Evolution não derrube o JR BI.
- O VPS não tem swap. Sem ele, um pico de memória faz o sistema matar um processo. Vale avaliar
  um swap pequeno junto com o card de backup.

### 2.11 Backup do servidor: pendente

O repositório não documenta nenhum backup do VPS. A política (o que copiar, para onde, com que
frequência e como testar a restauração) está em discussão no card
https://trello.com/c/ZL2mSPMQ. Até lá, o [infra.md](infra.md) descreve como fazer o dump e a
restauração da Evolution à mão.

### 2.12 Canal do "falar com atendente": decidido em 2026-12-23, WhatsApp

Quando um contato pede uma pessoa, o Copiloto avisa pelo WhatsApp todos os contatos ativos com perfil
**administrativo** da empresa, menos quem pediu. O e-mail foi descartado por enquanto porque a produção
não tem um servidor de envio (SMTP) configurado.

- Cada conversa gera no máximo um aviso por hora.
- Um contato ligado a um funcionário demitido ou inativo não recebe o aviso nem pode pedir um atendente.
- O administrativo responde direto no número da pessoa. O que ele escrever para o número do Copiloto é
  respondido pela IA.
- O Copiloto continua respondendo o contato enquanto ele espera.
- Sem nenhum contato administrativo para avisar, o contato é orientado a procurar o administrativo e a equipe
  de desenvolvimento recebe o erro.

### 2.13 Patamar de acerto da homologação: decidido em 2026-12-23, 90%

A liberação geral exige as duas condições juntas:

- **Zero vazamento** entre motoristas e entre empresas. Um único caso reprova, seja qual for a taxa de acerto.
- **Pelo menos 90% de acerto** nos casos de teste. O valor fica em `config/copilot_evaluation.yml`.

Como rodar os casos de teste e o roteiro do piloto estão em [homologacao.md](homologacao.md).

### 2.14 Números dos usuários no river-whatsapp: pendente

Cada usuário pode conectar o próprio número em `/whatsapp_device`, pelo river-whatsapp. Falta decidir se
eles passam para a Evolution ou são descontinuados.

O que o river-whatsapp faz hoje, levantado no código em 2026-12-23:

| Uso | Situação |
| --- | --- |
| Envio pelo número compartilhado | Nenhum fluxo do sistema usa |
| Recebimento no número compartilhado | A mensagem é gravada, sem resposta do Copiloto |
| Número de cada usuário | As conversas privadas recebidas são gravadas, mas nenhuma tela as mostra e nada é enviado por ele |

Recomendação: **descontinuar, sem migrar**.

- O sistema guarda conversas pessoais que não usa e que não têm prazo de exclusão: a limpeza de 180 dias
  (2.6) só alcança a Evolution.
- Migrar exigiria uma instância da Evolution por usuário, com mais memória no VPS e um QR Code para cada um.
- Só a tela de conectar o número deixa de existir. Nenhuma outra função depende dela.

Antes de decidir, rode o inventário da seção 8 do [infra.md](infra.md) para saber quantos usuários têm um
número registrado. Se a recomendação for aceita, avise-os e defina a exclusão das mensagens já gravadas, que
não pode ser desfeita. Até lá, a tela continua funcionando. A remoção fica no card
https://trello.com/c/QgIlhkW8.

## 3. Perguntas que continuam em aberto

- Onde está o código do serviço river-whatsapp (Baileys) e quem o mantém? É necessário para
  planejar a migração do gateway atual.

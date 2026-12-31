# Evolution API no VPS: subir, atualizar e restaurar

A Evolution API é o gateway do WhatsApp do Copiloto JR. Ela roda no mesmo VPS do JR BI, pelo
mesmo `deploy/compose.yaml`, com banco e cache próprios, separados do banco do JR BI. As decisões
que levaram a este desenho (versão, subdomínio, chaves, recursos do servidor) estão em
[decisoes.md](decisoes.md).

Os três serviços estão no `deploy/compose.yaml` e sobem no `deploy/release`. As variáveis que o
compose lê estão listadas, sem valores, em `deploy/.env.example`.

Fontes conferidas em 2026-12-18: o `docker-compose.yaml`, o `.env.example` e o `Dockerfile` da tag
`2.3.8` do repositório oficial (`evolution-foundation/evolution-api`) e a tag `v2.3.8` da imagem
`evoapicloud/evolution-api` no Docker Hub.

---

## 1. Desenho

| Serviço | Imagem | O que faz | Volume |
| --- | --- | --- | --- |
| `evolution` | `evoapicloud/evolution-api:v2.3.8` | API e manager (porta interna 8080) | `evolution_instances` em `/evolution/instances` |
| `evolution-db` | `postgres:15` (a versão do compose oficial) | Banco da Evolution | `evolution_pgdata` em `/var/lib/postgresql/data` |
| `evolution-redis` | `redis:7.4-alpine` | Cache da Evolution e chaves da sessão do WhatsApp (até 200 MB, com AOF) | `evolution_redis` em `/data` |

Regras:

- **Tag fixa em todas as imagens**, nunca `latest`. A atualização é sempre uma troca de tag
  testada antes (seção 5).
- **Nenhum `ports`** nesses serviços. Só o Traefik publica portas.
- **Limite de memória e CPU** em cada serviço (`deploy.resources.limits`), para que um problema
  na Evolution não derrube o JR BI: `evolution` 1 GiB e 1 CPU, `evolution-db` 512 MiB e 0,5 CPU,
  `evolution-redis` 256 MiB e 0,25 CPU.
- **O banco da Evolution não é o `db` do JR BI.** Cada um tem seu container, sua senha e seu
  volume.
- **Sem `docker rollout`.** A Evolution mantém uma única sessão do WhatsApp por instância: dois
  containers ao mesmo tempo disputariam a mesma sessão. Ela é recriada com
  `docker compose up -d --no-deps`, o que leva alguns segundos sem conexão. O WhatsApp entrega as
  mensagens recebidas nesse intervalo quando a sessão volta.

### Manager

O manager vem dentro da própria imagem e é servido em `/manager`, na mesma porta da API. O
Traefik publica o host `evolution.<APP_DOMAIN>` com HTTPS (Let's Encrypt), num roteador próprio,
separado do roteador do `web`. O host não tem restrição por IP: a API e o manager só respondem a
quem envia a `EVOLUTION_API_KEY` (cabeçalho `apikey`, ou o login do manager), então ela precisa ser
um segredo longo e aleatório. Se a diretoria preferir uma camada a mais, dá para somar um
`basicAuth` no roteador, que não conflita com a Evolution.

O `evolution` não é um subdomínio do JR BI: não entra no `HostModule`, no `config.hosts` nem na regra do roteador do `web`.

O manager chama a API pelo navegador. Por isso o host inteiro é publicado, e não só o caminho
`/manager`.

### Webhook da Evolution para o JR BI

O webhook (`POST /webhooks/evolution`) é uma rota do host `app`, como o webhook atual do WhatsApp.
A Evolution não deve chamar `http://web:3000`, por dois motivos:

- o Rails só atende a rota no host `app.<APP_DOMAIN>`;
- durante um deploy existem dois containers `web`, e o que está sendo desligado já responde 503.

Então a Evolution chama `https://app.<APP_DOMAIN>/webhooks/evolution`, e o serviço `traefik` ganha
o apelido de rede `app.${APP_DOMAIN}` (`networks.default.aliases`). Dentro do Docker esse nome
aponta para o Traefik, o certificado continua válido e o Traefik só entrega a requisição a um
`web` saudável. A chamada não sai do servidor.

O webhook é configurado por instância (não pelo webhook global), com os eventos de mensagem e de
conexão, pelo `Evolution::ProvisionInstanceCommand`. O token que o JR BI confere fica no
`Evolution::Instance` do número.

## 2. Variáveis

### `.env` do VPS

Adicione ao `.env` do `VPS_APP_PATH`, **antes** do primeiro deploy que traz os serviços. Sem
elas o `docker compose` recusa subir qualquer serviço e o deploy falha antes de trocar o `web`:

```bash
EVOLUTION_API_KEY=<chave global da Evolution>
EVOLUTION_DATABASE_PASSWORD=<senha do banco da Evolution>
```

Gere a chave e a senha com:

```bash
openssl rand -hex 32
```

Nunca escreva esses valores no repositório, em specs ou em documentos.

### Ambiente do container `evolution`

Os nomes abaixo são os do `.env.example` oficial da `2.3.8`. O compose monta cada valor a partir
do `.env` do VPS:

| Variável | Valor |
| --- | --- |
| `SERVER_URL` | `https://evolution.${APP_DOMAIN}` |
| `AUTHENTICATION_API_KEY` | `${EVOLUTION_API_KEY}` |
| `AUTHENTICATION_EXPOSE_IN_FETCH_INSTANCES` | `false` (não lista os tokens das instâncias) |
| `TELEMETRY_ENABLED` | `false` (o padrão da imagem é `true`) |
| `DATABASE_PROVIDER` | `postgresql` |
| `DATABASE_CONNECTION_URI` | `postgresql://evolution:${EVOLUTION_DATABASE_PASSWORD}@evolution-db:5432/evolution?schema=evolution_api` |
| `DATABASE_CONNECTION_CLIENT_NAME` | `transjrbi` |
| `CACHE_REDIS_ENABLED` | `true` |
| `CACHE_REDIS_URI` | `redis://evolution-redis:6379/6` |
| `CACHE_REDIS_PREFIX_KEY` | `evolution` |
| `CACHE_LOCAL_ENABLED` | `false` |
| `DEL_INSTANCE` | `false` (a instância não é apagada quando a conexão cai) |
| `WEBHOOK_GLOBAL_ENABLED` | `false` (o webhook é por instância) |
| `CONFIG_SESSION_PHONE_CLIENT` | `Copiloto JR` (nome mostrado em "Aparelhos conectados") |
| `LOG_LEVEL` | `ERROR,WARN,INFO` |
| `LOG_BAILEYS` | `error` |
| `LANGUAGE` | `pt-BR` |

O `DATABASE_SAVE_*` fica no padrão da imagem. O histórico que vale para o JR BI é o da tabela
`whatsapp_messages`; o banco da Evolution só guarda o estado dela.

### No JR BI

O JR BI não lê nenhuma variável de ambiente da Evolution. A URL, a chave, o nome da instância e o
token do webhook são cadastrados no submenu da Evolution, no menu Integrações (regra no
`AGENTS.md`). A chave cadastrada é a mesma `EVOLUTION_API_KEY` do `.env` do VPS.

## 3. Preparar o VPS (uma vez)

1. Adicione as variáveis da seção 2 ao `.env` do VPS.
2. Crie o registro DNS `evolution.<APP_DOMAIN>` apontando para o VPS.
3. Confira a folga de memória antes de subir (`free -h` e `docker stats --no-stream`). A medição de
   2026-12-18 está em [decisoes.md](decisoes.md).

## 4. Subir

O `deploy/release` sobe os três serviços antes do `web`, sem `docker rollout`. Primeiro o banco e o
Redis, esperando o healthcheck dos dois, e depois a API:

```bash
docker compose up -d --wait --no-deps evolution-db evolution-redis
```

```bash
docker compose up -d --no-deps evolution
```

O compose só recria um container quando a imagem ou a configuração dele mudou, então um deploy
comum do JR BI não derruba a sessão do WhatsApp.

Na primeira subida, a imagem cria as tabelas no banco da Evolution sozinha (script
`deploy_database.sh` do entrypoint).

Depois de subir, confira:

1. `https://evolution.<APP_DOMAIN>/` responde.
2. O manager (`https://evolution.<APP_DOMAIN>/manager`) pede a chave e não entra sem ela.
3. Os logs não têm erro de banco ou de Redis:

   ```bash
   docker compose logs --tail 100 evolution
   ```

A instância do Copiloto e a leitura do QR Code são feitas pela tela do JR BI, nas etapas
seguintes. O QR Code dá acesso ao número: nunca o registre em log nem o compartilhe por print.

### Criar a instância

O cadastro da conta, a instância e o QR Code são feitos pela tela, no host `app`. Combine antes de fazer em
produção: os passos criam a instância de verdade.

1. Em **Integrações > Evolution API**, informe a URL (`https://evolution.<APP_DOMAIN>`) e a chave global
   (a `EVOLUTION_API_KEY` do VPS). O número padrão é criado junto, com a instância `copiloto-jr`. Para outro setor,
   use **Copiloto JR > Números do WhatsApp > Novo Número**. Trocar o nome da instância de um número apaga do JR BI
   o token e a situação da instância anterior, que continua existindo na Evolution.
2. Em **Copiloto JR > Números do WhatsApp**, abra a **Conexão** do número e toque em **Gerar QR Code**. O botão cria a instância,
   configura o webhook e pode ser repetido sem duplicar nada. Os tokens da instância e do webhook são
   gerados e guardados no número. Se a instância já existir e o token dela não estiver no JR BI, a tela
   mostra o erro e nada é alterado.
3. Leia o QR Code da tela com o celular do chip da instância. Só quem pode alterar o recurso
   "Conexão do Copiloto" vê o código.

A remoção do provedor anterior, o river-whatsapp, está na seção 8.

### Desconectar o número

Em **Copiloto JR > Números do WhatsApp**, abra a **Conexão** do número, toque em **Desconectar** e confirme. A sessão do WhatsApp é encerrada, mas a
instância, os tokens e o webhook continuam: para voltar, basta gerar e ler um novo QR Code. A desconexão pelo
botão não gera alerta no Discord. A desconexão feita pelo celular gera, e a tela aberta mostra a mudança em até
um minuto.

### Validar o recebimento e a resposta

A Evolution entrega as mensagens recebidas e os eventos de conexão em `/webhooks/evolution`. Se ela
receber um erro 4xx, não tenta de novo, então rode os passos acima só depois do deploy que traz a rota.

O Copiloto responde assim que o tenant tem a chave da OpenAI no menu Integrações. Sem a chave, as
mensagens são só gravadas. Com ela, qualquer pessoa que escrever para o número recebe ao menos a
resposta padrão de número não liberado.

1. Cadastre o contato do teste no console, enquanto não há tela:

   ```ruby
   tenant.copilot_contacts.create!(name: 'Nome', phone: '(11) 99999-9999', profile_type: :administrative)
   ```

2. Do celular desse contato, mande um texto, um áudio e uma foto de um CT-e. Repita o áudio com um
   **iPhone**: há um relato de erro 400 da Evolution ao baixar áudios dele
   (https://github.com/evolution-foundation/evolution-api/issues/2550). Se acontecer, o Copiloto pede para
   gravar de novo ou escrever, e o erro aparece nas requisições HTTP do admin.
3. De um número sem cadastro, mande uma mensagem. A resposta padrão chega uma vez a cada 24 horas.

Áudios e fotos não ficam guardados no JR BI: só a transcrição do áudio. Eles continuam no banco e nos
servidores do WhatsApp usados pela Evolution, que é de onde o JR BI os lê.

### Alerta de conexão

Em produção, a queda da conexão é avisada no Discord: na hora, quando o WhatsApp desconecta o
aparelho e é preciso ler o QR Code de novo, e depois de 5 minutos, quando a Evolution continua
tentando reconectar.

Além dos eventos, o JR BI consulta a Evolution a cada 5 minutos, em cada empresa com a instância criada:

- **Ela não responde, dá erro ou recusa a chave:** o Discord recebe um aviso por queda, se a verificação
  seguinte também falhar. Não há aviso quando ela volta.
- **Ela responde com uma situação diferente da gravada:** algum evento se perdeu. A situação é corrigida, e a
  queda gera os avisos acima.

Ao receber o aviso de que a Evolution não responde, veja no `VPS_APP_PATH` se o container está de pé e o que
ele registrou:

```bash
docker compose ps evolution evolution-db evolution-redis
```

```bash
docker compose logs --tail 100 evolution
```

A verificação roda no container `jobs`. Se ele ou o VPS inteiro cair, não há aviso.

## 5. Atualizar

Faça uma versão por vez, fora do horário de maior uso, com alguém que possa ler o QR Code com o celular do
chip de produção.

### Antes

1. Leia as notas de todas as versões entre a atual e a nova em
   https://github.com/evolution-foundation/evolution-api/releases. Mudanças que exigem migração, licença
   (2.4.x) ou variável nova precisam de um card antes.
2. Compare o `.env.example` da versão nova com a tabela da seção 2.

### Homologação

Teste com o chip de homologação, em uma Evolution separada, com banco e volume próprios. Nunca use o banco,
o volume nem o chip de produção. Só siga se tudo funcionar:

- [ ] O container sobe e os logs não têm erro de banco ou de Redis.
- [ ] O QR Code é gerado e lido em **Copiloto JR > Números do WhatsApp**.
- [ ] Um texto, um áudio (também de um iPhone) e uma foto são recebidos e respondidos.
- [ ] Reiniciar o container mantém a instância conectada, sem um novo QR Code.
- [ ] **Desconectar** encerra a sessão, e um novo QR Code conecta de novo.

### Produção

1. Faça o backup da seção 6.
2. Troque a tag da imagem `evolution` no `deploy/compose.yaml`, num PR, e faça o deploy. O WhatsApp fica
   alguns segundos sem conexão, e as mensagens desse intervalo chegam quando ela volta.
3. Confira os itens da seção 4.
4. Em **Copiloto JR > Números do WhatsApp**, veja se o número continua conectado. Mande um texto e um áudio e espere a
   resposta.
5. Acompanhe o Discord por 15 minutos. Uma troca rápida não gera aviso; um aviso de que a Evolution não
   responde significa que ela não voltou.
6. Atualize a versão neste documento e em [decisoes.md](decisoes.md).

### Voltar atrás

Volte se a Evolution não responder em 15 minutos, se a instância não conectar nem com um novo QR Code ou se as
mensagens não forem recebidas ou respondidas.

1. Volte a tag anterior no `deploy/compose.yaml` e faça o deploy de novo.
2. Se a versão nova migrou o banco de um jeito que a anterior não lê, restaure o backup (seção 7).
3. Repita a conferência acima.

## 6. Backup

O banco, o Redis e as sessões da Evolution entram no backup do servidor, descrito em
[backup.md](../deploy/backup.md). Antes de toda atualização, rode mais um à mão, no `VPS_APP_PATH`, e espere
terminar sem erro:

```bash
bash backup
```

O Redis não é só cache: na 2.3.8, com o `CACHE_REDIS_ENABLED` ligado, as credenciais da sessão ficam no
banco da Evolution e as chaves de criptografia do WhatsApp ficam no Redis. Perder o Redis pode exigir um
novo QR Code.

## 7. Restaurar

O passo a passo está na seção 5 do [backup.md](../deploy/backup.md). O banco, o Redis e as sessões precisam
ser da mesma cópia. As mensagens recebidas enquanto a instância estava fora são entregues quando ela
reconecta.

## 8. Remoção do river-whatsapp

A Evolution é o único provedor do WhatsApp. O sistema deixou de usar o antigo, o river-whatsapp, no deploy de
2026-12-24, quando nenhum número de usuário estava mais registrado.

O deploy seguinte apaga só os **dados de acesso** a ele: a tabela `whatsapp_accounts`, os tokens dos números em
`whatsapp_devices` e a coluna `tenants.whatsapp_provider_type`. As mensagens ficam na base, com o usuário do
número que recebeu cada uma ([decisoes.md](decisoes.md), 2.14).

Falta, fora do sistema:

1. Desligar o servidor do river-whatsapp e apagar as sessões guardadas nele.
2. Remover a chave `whatsapp` das credentials, se ela existir.

### Parar o Copiloto

Se o número for bloqueado ou houver vazamento de dados, use **Copiloto JR > Números do WhatsApp > Conexão > Desconectar** e avise os
contatos para falar direto com o administrativo. Para retomar, gere um novo QR Code.

## 9. Arquivo das mensagens antigas

No dia 1º de cada mês as mensagens com mais de 180 dias vão para um TXT no Cloudflare R2 e saem da base
([decisoes.md](decisoes.md), 2.6). A empresa precisa ter o R2 configurado em **Integrações > Cloudflare R2**, com
as chaves nas credentials. Sem isso, nada é apagado e a equipe recebe o erro no Discord.

O nome do arquivo começa com as datas da primeira e da última mensagem dele, como
`2026-12-14_2026-12-31_<código>.txt`.

Para abrir um arquivo, copie o nome dele no painel da Cloudflare, na pasta `whatsapp_messages` do bucket da
empresa, e gere no console um link que vale por 15 minutos:

```ruby
R2::Client.for(Tenant.find(ID)).url(key: 'whatsapp_messages/NOME-DO-ARQUIVO.txt')
```

O arquivo tem conversas privadas: não o envie por e-mail ou mensagem, e apague a cópia baixada depois do uso.

Se o arquivo de um mês falhar, corrija a causa e rode de novo:

```ruby
Whatsapp::ArchiveExpiredMessagesJob.perform_later
```

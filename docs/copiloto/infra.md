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
| `evolution-redis` | `redis:7.4-alpine` | Cache da Evolution (até 200 MB, com AOF) | `evolution_redis` em `/data` |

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
Traefik publica o host `whatsapp.<APP_DOMAIN>` com HTTPS (Let's Encrypt), num roteador próprio,
separado do roteador do `web`. O host não tem restrição por IP: a API e o manager só respondem a
quem envia a `EVOLUTION_API_KEY` (cabeçalho `apikey`, ou o login do manager), então ela precisa ser
um segredo longo e aleatório. Se a diretoria preferir uma camada a mais, dá para somar um
`basicAuth` no roteador, que não conflita com a Evolution.

O `whatsapp` não é um subdomínio do JR BI: não entra no `HostModule`, no `config.hosts` nem na regra do roteador do `web`.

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
conexão, pelo `Evolution::ProvisionInstanceCommand`. O token que o JR BI confere fica no `Evolution::Account` do tenant.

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
| `SERVER_URL` | `https://whatsapp.${APP_DOMAIN}` |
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
2. Crie o registro DNS `whatsapp.<APP_DOMAIN>` apontando para o VPS.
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

1. `https://whatsapp.<APP_DOMAIN>/` responde.
2. O manager (`https://whatsapp.<APP_DOMAIN>/manager`) pede a chave e não entra sem ela.
3. Os logs não têm erro de banco ou de Redis:

   ```bash
   docker compose logs --tail 100 evolution
   ```

A instância do Copiloto e a leitura do QR Code são feitas pela tela do JR BI, nas etapas
seguintes. O QR Code dá acesso ao número: nunca o registre em log nem o compartilhe por print.

### Criar a instância

O cadastro da conta, a instância e o QR Code são feitos pela tela, no host `app`. Combine antes de fazer em
produção: os passos criam a instância de verdade.

1. Em **Integrações > Evolution API**, informe a URL (`https://whatsapp.<APP_DOMAIN>`) e a chave global
   (a `EVOLUTION_API_KEY` do VPS). O nome da instância é opcional: vazio, ele vira `copiloto-jr`. Trocar
   o nome apaga da conta o token e a situação da instância anterior, que continua existindo na Evolution.
2. Abra **Copiloto JR > Conexão** e toque em **Gerar QR Code**. O botão cria a instância,
   configura o webhook e pode ser repetido sem duplicar nada. Os tokens da instância e do webhook são
   gerados e guardados na conta. Se a instância já existir e o token dela não estiver na conta, a tela
   mostra o erro e nada é alterado.
3. Leia o QR Code da tela com o celular do chip da instância. Só quem pode alterar o recurso
   "Conexão do Copiloto" vê o código.

A troca do provedor em produção, com o período em paralelo e a volta, está na seção 8.

### Desconectar o número

Em **Copiloto JR > Conexão**, toque em **Desconectar** e confirme. A sessão do WhatsApp é encerrada, mas a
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
- [ ] O QR Code é gerado e lido em **Copiloto JR > Conexão**.
- [ ] Um texto, um áudio (também de um iPhone) e uma foto são recebidos e respondidos.
- [ ] Reiniciar o container mantém a instância conectada, sem um novo QR Code.
- [ ] **Desconectar** encerra a sessão, e um novo QR Code conecta de novo.

### Produção

1. Faça o backup da seção 6 e guarde os arquivos fora do VPS.
2. Troque a tag da imagem `evolution` no `deploy/compose.yaml`, num PR, e faça o deploy. O WhatsApp fica
   alguns segundos sem conexão, e as mensagens desse intervalo chegam quando ela volta.
3. Confira os itens da seção 4.
4. Em **Copiloto JR > Conexão**, veja se o número continua conectado. Mande um texto e um áudio e espere a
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

A política de backup do servidor ainda está em discussão (https://trello.com/c/ZL2mSPMQ). Até lá,
faça o backup à mão antes de toda atualização, no `VPS_APP_PATH`:

```bash
docker compose exec -T evolution-db pg_dump -U evolution -Fc evolution > evolution-$(date +%F).dump
```

```bash
docker run --rm -v transjrbi_evolution_instances:/data -v "$PWD:/backup" alpine tar czf /backup/evolution-instances-$(date +%F).tar.gz -C /data .
```

O volume se chama `transjrbi_evolution_instances` porque o projeto do compose é `transjrbi` (o mesmo prefixo dos containers). Guarde os arquivos fora do VPS. O Redis é só cache e não precisa de backup.

## 7. Restaurar

1. Pare a Evolution:

   ```bash
   docker compose stop evolution
   ```

2. Restaure o banco:

   ```bash
   docker compose exec -T evolution-db pg_restore -U evolution -d evolution --clean --if-exists < evolution-<data>.dump
   ```

3. Restaure as sessões:

   ```bash
   docker run --rm -v transjrbi_evolution_instances:/data -v "$PWD:/backup" alpine sh -c "rm -rf /data/* && tar xzf /backup/evolution-instances-<data>.tar.gz -C /data"
   ```

4. Suba de novo e confira a seção 4:

   ```bash
   docker compose up -d --no-deps evolution
   ```

Se a sessão não voltar conectada (o WhatsApp pode invalidar uma sessão antiga), leia o QR Code de
novo pela tela do JR BI, com o celular do chip da instância. As mensagens recebidas enquanto a
instância estava fora são entregues quando ela reconecta.

## 8. Virada para a Evolution em produção

### O que a troca muda

O provedor é o campo `whatsapp_provider_type` de cada empresa. Ele só decide por onde sai uma mensagem do
número compartilhado enviada **sem um provedor informado**, e hoje nenhum fluxo do sistema envia assim:

| Fluxo | Por onde sai | A troca muda? |
| --- | --- | --- |
| Resposta do Copiloto | Provedor que entregou a mensagem | Não |
| Aviso de "falar com atendente" | Sempre Evolution | Não |
| Número de cada usuário (`/whatsapp_device`) | Sempre river-whatsapp | Não |
| Envio futuro, sem provedor informado | Provedor da empresa | Sim |

Na prática, a virada é **conectar o chip definitivo e liberar os contatos**. A troca do campo faz os próximos
envios do sistema já nascerem na Evolution.

### Antes de trocar

- [ ] Piloto aprovado, com a tabela de [homologacao.md](homologacao.md) preenchida.
- [ ] Chip de produção definido, com alguém responsável por ele (decisão 2.4).
- [ ] O chip **não está conectado ao river-whatsapp**, nem como número compartilhado nem como número de um
      usuário. No celular dele, confira **Aparelhos conectados**.
- [ ] **Copiloto JR > Conexão** mostra o número conectado.
- [ ] A chave da OpenAI está cadastrada e há um contato administrativo ativo.

**Nunca ligue o mesmo chip aos dois provedores.** Os dois entregariam a mesma mensagem. No número
compartilhado, se o river-whatsapp gravar primeiro, a da Evolution pode ser tratada como repetida, e o
Copiloto não responde nem registra erro.

### Inventário

Abra o console no `VPS_APP_PATH`:

```bash
docker compose exec web bin/rails console
```

As consultas só leem o banco e devolvem totais e datas. Rode-as como estão: guardar as mensagens em uma
variável ou listá-las faz o console mostrar telefones e textos de conversas privadas. Guarde o resultado de
antes da troca:

```ruby
tenant = Tenant.find(ID)
tenant.whatsapp_devices.where.not(external_id: nil).count
tenant.whatsapp_messages.where.not(device_id: nil).group(:direction_type).count
tenant.whatsapp_messages.where.not(device_id: nil).maximum(:sent_at)
tenant.whatsapp_messages.where(device_id: nil).group(:provider_type, :direction_type).count
tenant.whatsapp_messages.where(device_id: nil).group(:provider_type, :direction_type).maximum(:sent_at)
```

Na ordem: usuários com número registrado, mensagens desses números, a data da última, mensagens dos números
compartilhados por provedor e a data da última de cada um. Um número registrado pode estar desconectado do
WhatsApp.

Se o river-whatsapp ainda recebe mensagens no número compartilhado, avise quem escreve para ele do número
novo: por lá, a mensagem é gravada, mas ninguém é avisado e o Copiloto não responde.

### Trocar

1. No console:

   ```ruby
   tenant.update!(whatsapp_provider_type: :evolution)
   ```

2. De um contato liberado, mande um texto e um áudio e espere as respostas.
3. Peça um atendente e confira se o administrativo recebeu o aviso.
4. De um número sem cadastro, mande uma mensagem: só pode chegar a resposta de número não liberado.
5. Anote a data e a hora da troca.

### Período em paralelo

Os dois serviços ficam no ar por **7 dias corridos**. O river-whatsapp continua atendendo os números dos
usuários e recebendo no número compartilhado antigo. Não apague a conta dele em **Integrações > WhatsApp**.

Todo dia, confira:

- **Copiloto JR > Conexão:** o número continua conectado.
- **Discord:** nenhum aviso de queda da Evolution nem de resposta que falhou.
- **Copiloto JR > Métricas:** o volume e os erros do dia.
- **Envios com problema**, no console:

  ```ruby
  tenant.whatsapp_messages.evolution.sent.where(sent_at: 1.day.ago..).group(:status_type).count
  ```

  `failed` é um envio recusado ou interrompido por falha de conexão. `unknown` é um envio que ficou sem
  resposta da Evolution. Nos dois casos, confira no celular do chip se a mensagem saiu.

A virada termina após 7 dias seguidos sem queda que exija um novo QR Code e sem resposta perdida. Se uma das
duas acontecer, corrija a causa e recomece a contagem. Só então comece a remoção do river-whatsapp, que
depende também da decisão sobre os números dos usuários ([decisoes.md](decisoes.md), 2.14).

### Voltar para o river-whatsapp

Volte se o número for bloqueado pelo WhatsApp, se a conexão não se mantiver nem com um novo QR Code ou se as
respostas falharem sem uma causa conhecida. Se houver vazamento de dados, comece pelo passo 2.

1. No console:

   ```ruby
   tenant.update!(whatsapp_provider_type: :river_whatsapp)
   ```

2. **O passo 1 não desliga o Copiloto.** Enquanto o número estiver conectado, ele continua recebendo e
   respondendo pela Evolution. Para parar, use **Copiloto JR > Conexão > Desconectar**.
3. Avise os contatos para falar direto com o administrativo. O river-whatsapp não responde com IA, então
   o atendimento volta a ser feito por pessoas.

A volta não apaga mensagens, contatos nem a instância. Para retomar, gere um novo QR Code, se tiver
desconectado, e repita **Trocar**.

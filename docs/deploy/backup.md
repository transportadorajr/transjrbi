# Backup do VPS: política, preparação e restauração

Duas vezes por dia o servidor copia os bancos, as sessões do WhatsApp e as configurações para um
bucket próprio no Cloudflare R2, criptografados pelo [restic](https://restic.net). Os scripts ficam em
`deploy/` e rodam no próprio VPS, fora do Rails, para funcionar mesmo com o JR BI fora do ar.

**O backup só começa depois da preparação da seção 3.** O deploy copia os scripts, mas não ativa nada.

---

## 1. Política

Definida em 2026-12-30, no card https://trello.com/c/ZL2mSPMQ.

| Item | Decisão |
| --- | --- |
| Perda de dados aceitável (RPO) | 12 horas |
| Tempo para voltar (RTO) | 4 horas, a confirmar no primeiro teste completo |
| Frequência | Todos os dias, às 2h10 e às 12h10 (horário de Brasília) |
| Destino | Bucket exclusivo no Cloudflare R2, fora do VPS |
| Retenção | As 4 últimas cópias, 7 diárias, 4 semanais e 3 mensais. As incompletas saem depois de 14 dias |
| Teste automático | Todo mês o banco do JR BI é restaurado em um Postgres temporário |
| Teste completo | Uma vez por semestre, pelo Desenvolvimento (seção 6) |

### O que é copiado

| Item | No backup | Observação |
| --- | --- | --- |
| Banco do JR BI | `transjrbi.dump` | O mais importante: tem o que não existe em nenhum outro sistema |
| Banco da Evolution | `evolution.dump` | Inclui as credenciais da sessão do WhatsApp |
| Redis da Evolution | `evolution-redis.rdb` | Guarda as chaves de criptografia da sessão, então não é só cache |
| Sessões da Evolution | `evolution_instances/` | Volume `/evolution/instances` |
| Arquivos do JR BI | `storage/` | Planilhas importadas do Atua, mantidas por 60 dias |
| `.env` do VPS | `env` | Só existe dentro do backup criptografado |
| Versões em uso | `images.txt` | As imagens que rodavam na hora da cópia |

Ficam de fora os certificados do Traefik, que são emitidos de novo, e os arquivos que já estão no R2.

### LGPD

Os bancos têm conversas de WhatsApp. Uma mensagem apagada da base continua nos backups até a última
cópia mensal que a contém expirar, cerca de 3 meses depois. **Pendente:** o Jurídico / RH confirmar
esse prazo, junto com os 180 dias da base ([decisoes.md](../copiloto/decisoes.md), 2.6).

### Limites conhecidos

- O token do R2 que fica no VPS pode apagar os backups. Quem invadir o servidor consegue destruí-los. Um
  snapshot do provedor do VPS cobre esse caso. **Pendente:** conferir no painel do provedor se ele já
  existe, com que frequência é feito e por quanto tempo é guardado.
- O VPS não tem swap. Um swap pequeno (2 GB) evita que um pico de memória derrube um processo.

## 2. Scripts

| Script | O que faz |
| --- | --- |
| `backup` | Gera os dumps, lê cada um até o fim, envia tudo e apaga as cópias vencidas. Com `--report`, também confere o repositório e avisa que está em dia |
| `backup_verify` | Restaura o último dump do JR BI em um Postgres temporário e sem rede, confere as tabelas principais e se ele tem menos de 24 horas |
| `backup_restic` | Roda um comando do restic com as chaves do `backup.env` |
| `backup_common` | Funções usadas pelos outros. Não é executado sozinho |

Se um item falhar, os outros ainda são enviados, a cópia fica marcada como `partial` e nenhum backup
antigo é apagado. Só uma cópia inteira recebe a marca `complete`.

### Avisos no Discord

- **❌** Uma falha é avisada assim que o script termina. Com o R2 fora do ar, o restic insiste por vários
  minutos antes de desistir.
- **✅** Todo domingo chega o aviso de que o backup está em dia, e no dia 1º, o do teste de restauração.
- **Se o ✅ de domingo não chegar, o backup parou.** Com o VPS ou o agendamento parado, não há quem avise.

## 3. Preparar (uma vez)

Os comandos rodam no `VPS_APP_PATH`, depois do deploy que traz os scripts.

1. No painel da Cloudflare, crie um bucket **só para o backup** e um token de API do R2 com leitura e
   escrita **apenas nesse bucket**. Não use o bucket nem o token do JR BI.
2. No Discord, crie um webhook para os avisos.
3. Crie o `backup.env`, separado do `.env`, porque os containers `web` e `jobs` recebem o `.env` inteiro:

   ```bash
   install -m 600 /dev/null backup.env
   ```

   Preencha com os nomes de `deploy/backup.env.example`, sem aspas nos valores:

   ```
   RESTIC_REPOSITORY=s3:https://<account_id>.r2.cloudflarestorage.com/<bucket>
   RESTIC_PASSWORD=<gerada com openssl rand -hex 32>
   AWS_ACCESS_KEY_ID=<do token do R2>
   AWS_SECRET_ACCESS_KEY=<do token do R2>
   AWS_DEFAULT_REGION=auto
   BACKUP_DISCORD_WEBHOOK_URL=<webhook do Discord>
   ```

4. **Guarde fora do VPS, no gerenciador de senhas:** o `backup.env` inteiro e a `RAILS_MASTER_KEY`. Sem a
   `RESTIC_PASSWORD` nenhum backup pode ser aberto. Sem a `RAILS_MASTER_KEY` os segredos das integrações,
   criptografados no banco, não podem ser lidos.
5. Confira se há disco livre. O dump é gravado sem compressão no VPS antes do envio, e apagado no fim:

   ```bash
   docker compose exec -T db psql -U transjrbi -d transjrbi_production -c "SELECT pg_size_pretty(pg_database_size('transjrbi_production'))"
   ```

   ```bash
   df -h .
   ```

6. Crie o repositório criptografado:

   ```bash
   bash backup_restic init
   ```

7. Rode o primeiro backup e o primeiro teste, e espere os dois avisos no Discord:

   ```bash
   bash backup --report
   ```

   ```bash
   bash backup_verify
   ```

8. Agende com `crontab -e`, no usuário que faz o deploy, trocando `<VPS_APP_PATH>`. O cron usa o fuso do
   servidor: confira com `timedatectl`. Os horários abaixo são para um servidor em **UTC**:

   ```
   10 5 * * 1-6 cd <VPS_APP_PATH> && bash backup >> backup.log 2>&1
   10 5 * * 0 cd <VPS_APP_PATH> && bash backup --report >> backup.log 2>&1
   10 15 * * * cd <VPS_APP_PATH> && bash backup >> backup.log 2>&1
   10 7 1 * * cd <VPS_APP_PATH> && bash backup_verify >> backup.log 2>&1
   ```

Antes de uma atualização da Evolution ou de uma mudança arriscada, rode `bash backup` à mão.

## 4. Consultar os backups

```bash
bash backup_restic snapshots
```

Para usar uma cópia que não seja a última, troque `latest` pelo ID dela nos comandos abaixo.

## 5. Restaurar

**Restaurar apaga os dados atuais.** Rode `bash backup` antes, se o servidor ainda responder, e combine com
a equipe. Os comandos tiram os arquivos do backup para a pasta atual. Eles têm dados pessoais: apague-os no fim.

### Banco do JR BI

1. Extraia o dump:

   ```bash
   bash backup_restic dump --tag complete latest /backup/transjrbi.dump > transjrbi.dump
   ```

2. Pare o que usa o banco:

   ```bash
   docker compose stop web jobs
   ```

3. Recrie o banco vazio e restaure:

   ```bash
   docker compose exec -T db dropdb -U transjrbi --force transjrbi_production
   ```

   ```bash
   docker compose exec -T db createdb -U transjrbi transjrbi_production
   ```

   ```bash
   docker compose exec -T db pg_restore -U transjrbi -d transjrbi_production --exit-on-error < transjrbi.dump
   ```

4. Suba de novo. O `web` roda as migrations que faltarem:

   ```bash
   docker compose start web jobs
   ```

5. Apague o arquivo extraído e confira o login, a Programação de embarques e a última importação do Atua. O que
   mudou no Atua depois da cópia volta nas importações; o que foi digitado no JR BI depois dela se perdeu.

### Evolution

O banco, o Redis e as sessões precisam ser da **mesma cópia**.

1. Extraia os arquivos:

   ```bash
   bash backup_restic dump --tag complete latest /backup/evolution.dump > evolution.dump
   ```

   ```bash
   bash backup_restic dump --tag complete latest /backup/evolution-redis.rdb > evolution-redis.rdb
   ```

   ```bash
   bash backup_restic dump --tag complete latest /backup/evolution_instances > evolution_instances.tar
   ```

2. Pare a Evolution e o Redis dela:

   ```bash
   docker compose stop evolution evolution-redis
   ```

3. Restaure o banco:

   ```bash
   docker compose exec -T evolution-db dropdb -U evolution --force evolution
   ```

   ```bash
   docker compose exec -T evolution-db createdb -U evolution evolution
   ```

   ```bash
   docker compose exec -T evolution-db pg_restore -U evolution -d evolution --exit-on-error < evolution.dump
   ```

4. Restaure o Redis. Ele usa AOF e ignoraria um `dump.rdb` apenas copiado para o volume, por isso o comando
   carrega o arquivo e gera o AOF antes de subir o serviço:

   ```bash
   docker run --rm -i -v transjrbi_evolution_redis:/data redis:7.4-alpine sh -c '
     rm -rf /data/* && cat > /data/dump.rdb && chown -R redis:redis /data &&
     redis-server --dir /data --appendonly no --daemonize yes && sleep 2 &&
     redis-cli CONFIG SET appendonly yes && sleep 1 &&
     until redis-cli INFO persistence | grep -q "aof_rewrite_in_progress:0"; do sleep 1; done
     redis-cli SHUTDOWN; chown -R redis:redis /data
   ' < evolution-redis.rdb
   ```

5. Restaure as sessões:

   ```bash
   docker run --rm -i -v transjrbi_evolution_instances:/data alpine sh -c 'rm -rf /data/* && tar xf - -C /data --strip-components=2' < evolution_instances.tar
   ```

6. Suba de novo e apague os arquivos extraídos:

   ```bash
   docker compose up -d --wait --no-deps evolution-redis
   ```

   ```bash
   docker compose up -d --no-deps evolution
   ```

7. Em **Copiloto JR > Números do WhatsApp**, veja se o número conectou. O WhatsApp pode recusar uma sessão antiga: nesse
   caso, gere e leia um novo QR Code com o celular do chip.

### Arquivos e `.env`

```bash
bash backup_restic dump --tag complete latest /backup/storage > storage.tar
```

```bash
sudo tar xpf storage.tar --strip-components=1
```

```bash
(umask 077 && bash backup_restic dump --tag complete latest /backup/env > env.restaurado)
```

Compare o `env.restaurado` com o `.env` antes de trocar.

### VPS novo

1. Instale o Docker Engine 25 ou mais novo e crie o `VPS_APP_PATH`, com a pasta `storage`. O projeto do compose
   precisa se chamar `transjrbi`, como os volumes dos comandos acima: use esse nome na pasta.
2. Copie o `deploy/` do repositório e crie o `backup.env` com os valores do gerenciador de senhas.
3. Extraia o `.env` e o `storage/` como acima e veja em `images.txt` a versão que rodava:

   ```bash
   bash backup_restic dump --tag complete latest /backup/images.txt
   ```

4. Suba só os bancos:

   ```bash
   docker compose up -d --wait db evolution-db
   ```

5. Restaure o banco do JR BI e a Evolution como acima, pulando os passos que param ou sobem serviços.
6. Aponte os registros DNS para o servidor novo e rode o `release` com a versão do `images.txt`:

   ```bash
   APP_VERSION=<versão> bash release
   ```

7. Atualize os secrets `VPS_*` do GitHub e refaça o agendamento da seção 3.

**Nunca deixe a Evolution rodando nos dois servidores**: eles disputariam a mesma sessão do WhatsApp.

## 6. Teste completo (uma vez por semestre)

Em uma máquina que não seja o VPS, siga "VPS novo" **até o banco do JR BI**, sem subir a Evolution nem o `jobs`,
que falariam com o WhatsApp e o Atua de verdade. Confira os dados, anote abaixo e apague tudo no fim.

| Data | Quem fez | Tempo até o banco voltar | Problemas |
| --- | --- | --- | --- |
| | | | |

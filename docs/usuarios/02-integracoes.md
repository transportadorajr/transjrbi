# Integrações

A tela **Integrações** reúne o acesso aos sistemas externos que o sistema usa para trabalhar
pela sua empresa. Ela fica no menu **Integrações > Configurações**, no endereço **app**, e só
aparece para quem tem permissão de Integrações.

## Integrações disponíveis

- **Atua:** endereço, usuário, senha e dispositivo autorizado usados para baixar os relatórios
  do ERP Atua (CT-es, manifestos, despesas, clientes e veículos).
- **WhatsApp:** tokens da API de WhatsApp usados para conectar o número de cada usuário e
  enviar mensagens.
- **TomTom:** chave usada para calcular as distâncias das rotas e os trechos vazios das viagens.
- **Cloudflare R2:** conta e bucket onde as imagens da sua empresa são guardadas.

Cada integração aparece em um quadro, que diz se ela está **Configurada** ou **Não
configurada** e quando foi alterada pela última vez.

## Como configurar

1. Abra **Integrações > Configurações**.
2. No quadro da integração, toque em **Configurar**.
3. Preencha os campos e toque em **Salvar Integração**.

No **Cloudflare R2** você informa o ID da conta Cloudflare (os 32 caracteres que aparecem no
painel do R2) e o nome do bucket. As chaves de acesso são configuradas pelo time da River, e o
quadro só aparece como **Configurada** quando elas também estiverem prontas.

Por segurança, senhas, tokens e chaves nunca são exibidos depois de salvos. Ao editar uma
integração, deixe esses campos em branco para manter o valor atual, ou preencha para
trocá-lo.

## O que acontece se uma integração não estiver configurada

- **Atua:** as importações dos relatórios falham com um aviso de configuração incompleta.
- **WhatsApp:** não é possível conectar um número nem enviar mensagens.
- **TomTom:** as distâncias novas e os trechos vazios deixam de ser calculados. As rotas já
  calculadas continuam aparecendo.
- **Cloudflare R2:** não é possível guardar novas imagens nem abrir as que já foram enviadas.

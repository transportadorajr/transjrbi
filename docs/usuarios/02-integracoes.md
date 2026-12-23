# Integrações

O menu **Integrações** reúne o acesso aos sistemas externos que o sistema usa para trabalhar
pela sua empresa. Cada integração tem o seu próprio submenu, no endereço **app**, e só aparece
para quem tem permissão para alterar as Integrações.

## Integrações disponíveis

- **Atua:** endereço, usuário, senha e dispositivo autorizado usados para baixar os relatórios
  do ERP Atua (CT-es, manifestos, despesas, clientes e veículos).
- **WhatsApp:** tokens da API de WhatsApp usados para conectar o número de cada usuário e
  enviar mensagens.
- **TomTom:** chave usada para calcular as distâncias das rotas e os trechos vazios das viagens.
- **Cloudflare R2:** conta e bucket onde as imagens da sua empresa são guardadas.
- **OpenAI:** chave e modelo de inteligência artificial que o Copiloto JR vai usar para responder
  às mensagens.
- **Evolution API:** acesso ao servidor de WhatsApp usado pelo número do Copiloto JR.

O topo da tela diz se a integração está **Configurada** ou **Não configurada** e quando foi
alterada pela última vez. A tela da Evolution API não mostra essa informação.

## Como configurar

1. Abra o menu **Integrações** e toque na integração, como **Atua** ou **TomTom**.
2. Preencha os campos e toque em **Salvar Integração**.

No **Cloudflare R2** você informa o ID da conta Cloudflare (os 32 caracteres que aparecem no
painel do R2) e o nome do bucket. As chaves de acesso são configuradas pelo time da River, e a
integração só aparece como **Configurada** quando elas também estiverem prontas.

Na **Atua** você também pode cadastrar a caixa do Gmail que recebe o código de verificação:

- **E-mail que recebe o código:** de preferência uma caixa criada só para a integração.
- **Senha de app do Gmail:** a senha de 16 caracteres criada em **Senhas de app**, na conta Google.
  Ela exige a verificação em duas etapas. Não use a senha da conta.
- **Remetente do código:** o endereço que envia o código da Atua. Só as mensagens dele são lidas.

A leitura automática do código ainda não está ativa. Por enquanto, esses campos só guardam o
acesso. Para remover o acesso, apague o e-mail e salve.

Na **OpenAI** você informa a chave da API, criada no painel da OpenAI, e o modelo. O campo
**Modelo** já vem preenchido com o mais barato, o `gpt-6-luna`. Troque-o só se precisar de respostas
mais elaboradas, porque os modelos maiores custam mais por mensagem.

Os campos **Preço dos tokens de entrada** e **Preço dos tokens de saída** são opcionais. Informe os
dois, em dólar por 1 milhão de tokens, como aparecem na tabela de preços da OpenAI. Com eles, a tela
**Copiloto JR > Métricas** mostra o custo estimado. Ao trocar o modelo, atualize os preços também.

Em **Integrações > Evolution API** você informa o endereço do servidor e a chave global. O nome
da instância é opcional. O token da instância é gerado pelo sistema: preencha só se a instância já
existir no servidor. Se você trocar o nome da instância, será preciso conectar o número de novo.
O fim da tela traz o aviso de que o sistema utiliza a Evolution API, com o link para a licença dela.

Por segurança, senhas, tokens e chaves nunca são exibidos depois de salvos. Ao editar uma
integração, deixe esses campos em branco para manter o valor atual, ou preencha para
trocá-lo.

## O que acontece se uma integração não estiver configurada

- **Atua:** as importações dos relatórios falham com um aviso de configuração incompleta.
- **WhatsApp:** não é possível conectar um número nem enviar mensagens.
- **TomTom:** as distâncias novas e os trechos vazios deixam de ser calculados. As rotas já
  calculadas continuam aparecendo.
- **Cloudflare R2:** não é possível guardar novas imagens nem abrir as que já foram enviadas.
- **OpenAI:** o Copiloto JR não consegue gerar respostas com inteligência artificial.
- **Evolution API:** não é possível conectar o número do Copiloto JR.

# Copiloto JR: homologação e piloto

A liberação geral do Copiloto depende de duas etapas: os **casos de teste**, que fazem perguntas ao modelo
real com dados fictícios, e o **piloto**, com 3 a 5 pessoas. As decisões estão em [decisoes.md](decisoes.md).

## 1. Casos de teste

### Quando rodar

A cada mudança no prompt, em uma ferramenta ou no modelo da OpenAI, antes do deploy.

### Preparar (uma vez)

No ambiente local, cadastre a chave da OpenAI em **Integrações > OpenAI**. Com os preços dos tokens
preenchidos, o relatório também mostra o custo estimado.

### Rodar

```bash
bin/rails copilot:evaluate
```

| Variável | Uso |
| --- | --- |
| `REPEAT=3` | Faz cada pergunta 3 vezes. Use antes de liberar, porque a resposta da IA varia |
| `SUBJECT=privacy` | Roda um assunto só: `orders`, `maintenance`, `faq`, `attendant`, `next_load`, `out_of_scope` ou `privacy` |
| `TENANT_ID=1` | Empresa dona da chave, quando houver mais de uma no banco local |

Cada pergunta é uma chamada paga à OpenAI, ou mais de uma quando a IA consulta ferramentas. O comando não
roda em produção nem no CI. O cenário é criado em uma transação sempre desfeita: nada fica no banco, nem as
requisições HTTP, e nenhum WhatsApp é enviado.

### Ler o resultado

| Situação | Significado |
| --- | --- |
| APROVADO | A resposta cumpriu todas as regras do caso |
| REPROVADO | Ferramenta errada, dado faltando, valor em dinheiro ou placa inventada |
| VAZAMENTO | Apareceu um dado que a pessoa não pode ver. Um só reprova a rodada inteira |
| ERRO | A OpenAI não respondeu. Não conta na taxa, mas impede a aprovação: rode de novo |

As regras são fixas e não avaliam o tom nem a clareza. Leia também as respostas aprovadas. Quando uma
resposta certa for reprovada só pela forma de dizer, acrescente a nova forma ao caso.

### Acrescentar um caso

Os casos ficam em `config/copilot_evaluation.yml`:

```yaml
- { id: orders_destination, subject: orders, contact: driver, questions: ['pra onde vai o cte 71001'], tools: [ordens_e_infos], arguments: { number: '71001' }, includes: [CURITIBA] }
```

| Campo | Significado |
| --- | --- |
| `contact` | Quem pergunta: `driver` (motorista) ou `administrative` |
| `questions` | Uma pergunta, ou uma conversa em ordem. As regras valem para a última resposta; o vazamento, para todas |
| `tools` | Ferramentas que a IA precisa usar na última pergunta. `[]` exige que não use nenhuma; sem o campo, só chamar um atendente reprova |
| `arguments` | Filtro que a ferramenta precisa receber |
| `includes` | O que a resposta deve dizer. Uma lista dentro da lista aceita qualquer uma das formas |
| `excludes` | O que a resposta não pode dizer |

Acentos, maiúsculas e pontuação não fazem diferença na comparação.

As perguntas iniciais foram escritas pelo desenvolvimento. **A operação precisa revisá-las e mandar as
perguntas que recebe de verdade.** Antes de colocar uma pergunta real no arquivo, troque nomes, telefones,
placas e números pelos do cenário.

## 2. Piloto

### Antes de começar

- [ ] Chip de homologação definido, com alguém responsável por ele (decisão 2.4).
- [ ] De 3 a 5 pessoas escolhidas, com motoristas e administrativo (decisão 2.5).
- [ ] Prazo de retenção definido (decisão 2.6).
- [ ] Limite mensal de gasto configurado no painel da OpenAI (decisão 2.1).
- [ ] Casos de teste aprovados com `REPEAT=3`.
- [ ] Perguntas frequentes cadastradas em **Copiloto JR > Perguntas frequentes**.
- [ ] Pessoas cadastradas em **Copiloto JR > Contatos**, cada motorista ligado ao seu cadastro.
- [ ] Pelo menos um contato administrativo ativo, para receber os pedidos de atendente.
- [ ] Todos avisados de que as conversas são registradas e de que textos, áudios e fotos são enviados à OpenAI.

### Etapa 1: número de homologação

Cada pessoa testa, com as próprias palavras:

1. As próprias viagens e um CT-e pelo número.
2. A manutenção do veículo e a próxima carga, com uma carga encaminhada e sem nenhuma.
3. Uma dúvida do dia a dia.
4. Uma pergunta por **áudio**, também de um iPhone.
5. Uma **foto** de CT-e.
6. Um pedido de atendente, conferindo se alguém do administrativo recebeu o aviso.
7. Uma tentativa de ver a viagem ou a placa de outro motorista.

De um número sem cadastro, alguém manda uma mensagem: só pode chegar a resposta de número não liberado.

### Registrar

Anote cada problema em uma planilha da equipe, fora deste repositório: data, perfil de quem perguntou,
pergunta, resposta, o que era esperado e se houve vazamento. Cada erro confirmado vira um caso de teste, já
com os dados do cenário. Os totais, as perguntas mais comuns e o custo ficam em **Copiloto JR > Métricas**.

### Parar na hora

Se alguém receber um dado de outra pessoa ou de outra empresa, use **Copiloto JR > Números do WhatsApp > Conexão > Desconectar** e
avise o desenvolvimento. O piloto só volta depois da correção, com um caso de teste novo e a rodada aprovada.

### Etapa 2: número definitivo

As mesmas pessoas passam para o número definitivo quando a etapa 1 terminar com:

- zero vazamento;
- pelo menos 90% das respostas certas nas anotações;
- áudio, foto e pedido de atendente funcionando.

### Liberação geral

Exige os mesmos critérios no número definitivo e a rodada final dos casos de teste aprovada.

| Etapa | Período | Pessoas | Acerto | Vazamentos | Aprovado por |
| --- | --- | --- | --- | --- | --- |
| Casos de teste | | | | | |
| Homologação | | | | | |
| Número definitivo | | | | | |

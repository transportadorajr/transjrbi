---
title: Conversas antigas de WhatsApp passam a ser arquivadas
date: 2026-12-24
pages:
  - integracoes
reason: |
  As conversas precisam estar disponíveis para auditorias, sem ficar no sistema por tempo
  indeterminado.
---
- Uma vez por mês, as mensagens de WhatsApp com mais de 180 dias são salvas em um arquivo no
  **Cloudflare R2** da sua empresa e depois apagadas do sistema.
- Se o arquivo não puder ser salvo, nenhuma mensagem é apagada.
- As métricas do **Copiloto JR** mostram só as mensagens que ainda estão no sistema.

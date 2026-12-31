---
title: Chegada na descarga pelo endereço da nota fiscal
date: 2026-12-31
pages:
  - programacao-de-embarques
reason: |
  Quando a cidade de destino do CT-e era diferente da cidade do destinatário da nota fiscal, a chegada era
  procurada na cidade errada.
---
Na aba **Tempos** da **Programação de embarques**, a chegada na descarga considera sempre o endereço do
destinatário da nota fiscal, como está no cadastro do Atua.

- A cidade mostrada na descarga é a do destinatário, mesmo quando o CT-e traz outra cidade de destino.
- Quando o caminhão não é visto no endereço, o tempo continua **Aproximado (cidade)**, agora na cidade do
  destinatário.
- Para destinatário no exterior, ou sem cidade ou estado no cadastro, continua valendo a cidade de destino
  do CT-e.
- O embarque não mudou.

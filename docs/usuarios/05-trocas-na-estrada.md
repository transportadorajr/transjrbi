# Trocas na estrada

A tela **Trocas na estrada** fica no módulo de **Manutenção** e guarda as trocas de óleo, de
bateria e do filtro de Arla feitas fora da oficina. A última troca de cada item define quando o
cavalo precisa da próxima, que aparece nos **Alertas de troca**.

## Trocas que vêm do Atua

As despesas lançadas no Atua com os históricos abaixo viram trocas sozinhas, sem precisar
registrar nada:

- **512 – TROCA DE OLEO:** troca de óleo completa.
- **330 – BATERIA VEICULOS:** troca de bateria.

Só entram as despesas com a placa de um cavalo da frota própria. A coluna **Custo** mostra o
valor da despesa, e o filtro **Origem** separa as trocas do Atua das registradas no sistema.

Quando a despesa é excluída no Atua, a troca criada por ela também sai da tela.

## KM da troca

Na troca de óleo, o sistema lê o KM escrito na nota fiscal (por exemplo, `KM: 283275`) e usa
esse valor como o KM do cavalo naquele dia.

O sistema nunca aceita um KM menor do que o último KM conhecido do cavalo. Quando a nota não traz
o KM, quando o KM é menor do que o último ou quando é uma troca de bateria, a troca entra com um
KM estimado (a última leitura somada ao KM das viagens desde então) e recebe a marca **KM a
conferir**. Essas trocas não contam como leitura de KM do cavalo.

Para tirar a marca, toque em **Alterar**, informe o KM do painel e salve. Uma troca de bateria
também pede o intervalo até a próxima troca; enquanto ela não tiver intervalo, não gera alerta.

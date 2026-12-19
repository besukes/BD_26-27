# 05 Implementação física

Tarefas 5.3 (vistas, interrogações SQL e índices) e 5.4 (procedimentos, funções e gatilhos)
do plano, que no relatório correspondem às secções 5.5 a 5.8 do enunciado. Para a testar foi preciso ter o esquema e o povoamento, que
ainda não existiam, por isso também ficaram escritos.

| O quê | Onde |
|---|---|
| Esquema físico (5.1), uma tabela por ficheiro | `sql/schema/01_codpostal.sql` a `10_auditoria.sql`, pela ordem do `run_all.sql` |
| Povoamento (5.3) | `sql/povoamento/povoamento.sql` |
| Vistas (5.5) | `sql/queries/01_vistas.sql` |
| Interrogações RM01–RM20 (5.6) | `sql/queries/02_interrogacoes.sql` |
| Índices (5.7) | `sql/queries/03_indices.sql` e a medição em `indices_desempenho.md` |
| Procedimentos, funções e gatilhos (5.8) | `sql/queries/04_procedimentos_funcoes_gatilhos.sql` |
| Testes | `sql/testes/testar.sh` (recria a BD, corre tudo pela ordem e, no fim, os 77 testes de `testes_procedimentos.sql`) |
| Texto do relatório da 5.8 (LaTeX) | `relatorio_5.8_procedimentos.tex` |

O esquema segue os requisitos RD01–RD16 e RC07–RC17 de `docs/01_definicao` e o modelo
conceptual melhorado (com Funcionários, Marca, pagamento, microchip, motivo e posologia).
O `relacional/clinica_mrelacional.mwb` ainda tem o modelo antigo e tem de ser atualizado
para bater certo com estas tabelas.

Ordem para correr à mão (por exemplo no MySQL Workbench): `sql/schema/run_all.sql` (dentro
de `sql/schema`), depois `povoamento.sql`, `01_vistas.sql`, `02_interrogacoes.sql` e
`03_indices.sql` e `04_procedimentos_funcoes_gatilhos.sql`. As escritas de
`02_interrogacoes.sql` correm numa transação que termina em `ROLLBACK`; os testes da 5.8 alteram
os dados, mas o `testar.sh` recria sempre a BD de raiz, por isso pode ser repetido.

## Procedimentos, funções e gatilhos (5.8)

| Tipo | Objetos | Requisitos |
|---|---|---|
| Funções | `fn_valor_consulta`, `fn_horario_livre`, `fn_divida_cliente` | RM11, RC14, RC10, RM12 |
| Procedimentos | `sp_agendar_consulta`, `sp_reagendar_consulta`, `sp_cancelar_consulta`, `sp_registar_resultado`, `sp_passar_receita` (transação), `sp_registar_pagamento`, `sp_entrada_stock`, `sp_inativar_animal` (transação) | RM02, RM05, RM06, RM09, RM10, RC11–RC16 |
| Gatilhos | horário livre e ciclo de vida da consulta, valor pago calculado, stock baixa com a receita, auditoria de cancelamentos/pagamentos/stock, nada se apaga | RC10–RC17 |

O exemplo de transação pedido no enunciado é `sp_passar_receita`: se faltar stock num dos
medicamentos, faz `ROLLBACK` e não fica gravada nenhuma linha da receita nem nenhuma baixa de stock.

Os gatilhos são criados depois do povoamento. `sql/testes/gerar_carga.py` (carga dos índices) tem
de correr antes de `04_procedimentos_funcoes_gatilhos.sql`, porque insere consultas já realizadas e
pagas, que os gatilhos recusam. Falta, na criação de utilizadores (5.2), dar a cada perfil
`EXECUTE` nos procedimentos que lhe cabem.

Testado em MySQL 8.0.46.

**Declaração de IA:** estes scripts e a medição dos índices foram gerados com o Claude
(Anthropic, modelo Claude Opus 5.5) e testados em MySQL 8.0. Isto tem de constar no anexo
"Declaração de Utilização de Ferramentas de IA", com a revisão feita pelo grupo.

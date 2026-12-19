# 05 Implementação física

Tarefa 5.3 do plano (vistas, interrogações SQL e índices), que no relatório corresponde às
secções 5.5 a 5.7 do enunciado. Para a testar foi preciso ter o esquema e o povoamento, que
ainda não existiam, por isso também ficaram escritos.

| O quê | Onde |
|---|---|
| Esquema físico (5.1), uma tabela por ficheiro | `sql/schema/01_codpostal.sql` a `10_auditoria.sql`, pela ordem do `run_all.sql` |
| Povoamento (5.3) | `sql/povoamento/povoamento.sql` |
| Vistas (5.5) | `sql/queries/01_vistas.sql` |
| Interrogações RM01–RM20 (5.6) | `sql/queries/02_interrogacoes.sql` |
| Índices (5.7) | `sql/queries/03_indices.sql` e a medição em `indices_desempenho.md` |
| Testes | `sql/testes/testar.sh` (recria a BD e corre tudo pela ordem) |

O esquema segue os requisitos RD01–RD16 e RC07–RC17 de `docs/01_definicao` e o modelo
conceptual melhorado (com Funcionários, Marca, pagamento, microchip, motivo e posologia).
O `relacional/clinica_mrelacional.mwb` ainda tem o modelo antigo e tem de ser atualizado
para bater certo com estas tabelas.

Ordem para correr à mão (por exemplo no MySQL Workbench): `sql/schema/run_all.sql` (dentro
de `sql/schema`), depois `povoamento.sql`, `01_vistas.sql`, `02_interrogacoes.sql` e
`03_indices.sql`. As escritas de `02_interrogacoes.sql` correm numa transação que termina em
`ROLLBACK`, por isso o script pode ser repetido sem alterar os dados.

Testado em MySQL 8.0.46.

**Declaração de IA:** estes scripts e a medição dos índices foram gerados com o Claude
(Anthropic, modelo Claude Opus 5.5) e testados em MySQL 8.0. Isto tem de constar no anexo
"Declaração de Utilização de Ferramentas de IA", com a revisão feita pelo grupo.

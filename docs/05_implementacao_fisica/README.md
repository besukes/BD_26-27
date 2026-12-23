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
| Gatilhos (marcações, preço e auditoria) | `sql/gatilhos/gatilhos.sql` |
| Testes | `sql/testes/testar.sh` (recria a BD, corre tudo pela ordem e acaba em `testes_gatilhos.sql`) |

O esquema segue os requisitos RD01–RD16 e RC07–RC17 de `docs/01_definicao` e o modelo
conceptual melhorado (com Funcionários, Marca, pagamento, microchip, motivo e posologia).
O `relacional/clinica_mrelacional.mwb` ainda tem o modelo antigo e tem de ser atualizado
para bater certo com estas tabelas.

Ordem para correr à mão (por exemplo no MySQL Workbench): `sql/schema/run_all.sql` (dentro
de `sql/schema`), depois `povoamento.sql`, `01_vistas.sql`, `gatilhos.sql`,
`02_interrogacoes.sql` e `03_indices.sql`. Os gatilhos vêm depois do povoamento, porque este
carrega consultas antigas já pagas ou canceladas. As escritas de `02_interrogacoes.sql` correm numa transação que termina em
`ROLLBACK`, por isso o script pode ser repetido sem alterar os dados.

## Preço da consulta, marcações e auditoria

- **Preço guardado.** `Consulta.preco` é copiado da especialidade do veterinário quando a consulta
  é marcada e só muda se a consulta passar para outro veterinário. `vw_valor_consulta` soma este
  preço aos medicamentos, por isso subir o preço de uma especialidade não altera consultas antigas.
  No povoamento, a consulta 2 mostra isso: foi marcada a 40 euros e a Dermatologia custa hoje 45.
- **Marcações (RC10, RD11).** São recusadas se o veterinário ou o animal já tiver outra consulta
  nesse dia e hora, ou se quem marca não for rececionista. As canceladas não ocupam o horário. A
  regra compara a hora de início; não há duração da consulta nos requisitos.
- **Auditoria (RC17).** Os cancelamentos, os pagamentos (registo, alteração e anulação) e as mudanças
  de stock ficam em `Auditoria` com o utilizador ligado, a data e a hora. O motivo do cancelamento é
  opcional: `SET @motivo_cancelamento = '...';` antes do `UPDATE`.
- **Ainda não imposto por gatilhos:** receita só em consulta realizada (RC11), baixa automática do
  stock (RC12), só uma consulta realizada passar a paga (RC15) e nada se apagar (RC16).

Testado em MySQL 8.0.46.

# Índices: medição antes e depois (5.7)

Para ver se os índices de `sql/queries/03_indices.sql` valem a pena, a BD foi carregada com uma carga
maior do que o povoamento de exemplo, gerada por `sql/testes/gerar_carga.py`:

| Tabela | Linhas |
|---|---|
| Consulta | 27 900 (cerca de 3 anos a 30 consultas por dia) |
| Receita | 13 813 |
| Animal / Cliente | 3 012 / 2 008 |
| CodigoPostal | 1 506 |
| Auditoria | 60 006 |

Correu-se `sql/testes/explain_indices.sql` (EXPLAIN ANALYZE) antes e depois de `03_indices.sql`,
em MySQL 8.0.46. Tempos de uma execução, no mesmo servidor:

| Interrogação | Sem os índices novos | Com os índices novos | Índice usado |
|---|---|---|---|
| RM04 agenda de um dia | 15,1 ms, lê as 27 900 consultas | 0,03 ms, lê só as do dia | `idx_consulta_estado_data` |
| RM04 consultas pagas num dia | 22,2 ms | 0,07 ms | `idx_consulta_estado_data` |
| RM07 histórico de um animal | 0,21 ms (índice da FK) | 0,24 ms, já ordenado por data e hora | `idx_consulta_animal_data_hora` |
| RM12 consultas por pagar | 43,7 ms | 11,1 ms | `idx_consulta_estado_data` |
| RM03 animal pelo nome (`LIKE 'x%'`) | 1,9 ms, lê os 3 012 animais | 0,2 ms, pesquisa por intervalo | `idx_animal_nome` |
| RM18 veterinários × localidade | 9,5 ms | 8,0 ms, parte da localidade | `idx_codpostal_localidade` |
| RM20 canceladas com quem cancelou | 22 112 ms | 37,6 ms | `idx_auditoria_registo` |

Conclusões:

- O maior ganho é em RM20. Sem índice, a vista `vw_consultas_canceladas` procura o último
  cancelamento de cada consulta percorrendo toda a auditoria (60 000 linhas) uma vez por consulta.
  Com `(tabela, operacao, id_registo, data_hora)` cada procura lê uma só entrada do índice. Como a
  auditoria só cresce (nunca se apaga nada, RC16), este índice é o mais importante.
- `(estado, data)` serve quase todas as listagens do dia-a-dia (agenda, por pagar, faturação por período).
- Em RM07 o tempo é igual, porque o índice da FK já filtrava pelo animal. O índice composto deixa as
  linhas já pela ordem cronológica e fica no lugar do índice da FK, por isso não custa um índice a mais.
- Os índices compostos que começam pela coluna de uma FK ficam no lugar do índice que o InnoDB cria
  sozinho para essa FK (`fk_consulta_animal`, `fk_consulta_veterinario`). Por isso a tabela Consulta
  fica com 5 índices e não com 7.

Para repetir:

```sh
# na raiz do repositório
mysql -u root -e "DROP SCHEMA IF EXISTS VetCare"
(cd sql/schema && mysql -u root < run_all.sql)
mysql -u root < sql/povoamento/povoamento.sql
mysql -u root < sql/queries/01_vistas.sql
python3 sql/testes/gerar_carga.py > /tmp/carga.sql && mysql -u root < /tmp/carga.sql
mysql -u root < sql/testes/explain_indices.sql > antes.txt
mysql -u root < sql/queries/03_indices.sql
mysql -u root -e "ANALYZE TABLE VetCare.Consulta, VetCare.Animal, VetCare.CodigoPostal, VetCare.Auditoria"
mysql -u root < sql/testes/explain_indices.sql > depois.txt
```

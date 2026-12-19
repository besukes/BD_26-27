-- Planos de execução (EXPLAIN ANALYZE) das interrogações usadas para escolher os índices.
-- Correr com a carga de sql/testes/gerar_carga.py, antes e depois de sql/queries/03_indices.sql.
USE VetCare;
SET @dia='2026-12-10', @id_animal=150, @localidade='Porto', @inicio='2026-01-01', @fim='2026-12-31';
SELECT 'RM04' q; EXPLAIN ANALYZE SELECT veterinario, hora, animal FROM vw_agenda WHERE data=@dia ORDER BY veterinario, hora;
SELECT 'RM04b realizadas no dia' q; EXPLAIN ANALYZE SELECT * FROM Consulta WHERE estado='paga' AND data=@dia;
SELECT 'RM07' q; EXPLAIN ANALYZE SELECT data,hora,medicamento FROM vw_historico_clinico WHERE id_animal=@id_animal ORDER BY data,hora;
SELECT 'RM12' q; EXPLAIN ANALYZE SELECT * FROM vw_consultas_por_pagar;
SELECT 'RM03' q; EXPLAIN ANALYZE SELECT * FROM vw_ficha_animal WHERE animal LIKE 'Animal012%';
SELECT 'RM18' q; EXPLAIN ANALYZE SELECT vv.veterinario FROM vw_veterinarios vv WHERE NOT EXISTS (SELECT 1 FROM Consulta co JOIN Animal a ON a.id_animal=co.id_animal JOIN Cliente c ON c.id_cliente=a.id_cliente JOIN CodigoPostal cp ON cp.cod_postal=c.cod_postal WHERE co.id_veterinario=vv.id_veterinario AND co.estado IN ('realizada','paga') AND cp.localidade=@localidade);
SELECT 'RM20' q; EXPLAIN ANALYZE SELECT * FROM vw_consultas_canceladas WHERE data_cancelamento >= @inicio;

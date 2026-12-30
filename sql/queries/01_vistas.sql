-- =============================================================================
-- VetCare — 5.5 Vistas de utilização
-- Cada vista serve um ou mais requisitos de exploração (RM) e um ou mais perfis
-- (folha "Vistas x dados" do plano). As permissões sobre as vistas ficam no
-- script de utilizadores (5.2); aqui fica, em comentário, o perfil a que se destinam.
-- Autor(es):
-- =============================================================================

USE VetCare;

-- -----------------------------------------------------------------------------
-- V1. Ficha do animal com o dono e os contactos            (RM01, RM03)
-- Perfis: rececionista, veterinário, direção.
-- Junta numa linha o que a receção procura ao balcão: o animal, o dono, a
-- morada completa e todos os telefones do dono (GROUP_CONCAT).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_ficha_animal AS
SELECT a.id_animal,
       a.nome                 AS animal,
       a.especie,
       a.sexo,
       a.data_nascimento,
       TIMESTAMPDIFF(YEAR, a.data_nascimento, CURDATE()) AS idade_anos,
       a.microchip,
       a.estado,
       c.nif                  AS nif_cliente,
       c.nome                 AS cliente,
       c.email                AS email_cliente,
       (SELECT GROUP_CONCAT(t.telefone ORDER BY t.telefone SEPARATOR ', ')
          FROM Telefones_Clientes t
         WHERE t.nif_cliente = c.nif) AS telefones,
       c.rua,
       c.cod_postal,
       cp.localidade
  FROM Animais AS a
  JOIN Clientes AS c           ON c.nif = a.nif_dono
  JOIN CodigosPostais AS cp   ON cp.cod_postal = c.cod_postal;

-- -----------------------------------------------------------------------------
-- V2. Veterinários com especialidade e preço                (RM02, RM14)
-- Perfis: todos exceto armazém. Usada na marcação para escolher o veterinário
-- e saber o preço base da consulta.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_veterinarios AS
SELECT v.id_funcionario       AS id_veterinario,
       f.nome                 AS veterinario,
       v.cedula_profissional,
       f.email,
       e.id_especialidade,
       e.designacao           AS especialidade,
       e.preco                AS preco_consulta
  FROM Veterinarios AS v
  JOIN Funcionarios AS f   ON f.id_funcionario   = v.id_funcionario
  JOIN Especialidades AS e ON e.id_especialidade = v.id_especialidade;

-- -----------------------------------------------------------------------------
-- V3. Agenda de consultas                                    (RM02, RM04)
-- Perfis: rececionista, veterinário, direção.
-- Só consultas ainda por realizar (estado 'agendada').
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_agenda AS
SELECT co.id_consulta,
       co.dia_consulta,
       co.hora_inicio,
       co.id_veterinario,
       vv.veterinario,
       vv.especialidade,
       co.motivo,
       a.id_animal,
       a.nome                 AS animal,
       a.especie,
       c.nome                 AS cliente,
       (SELECT GROUP_CONCAT(t.telefone ORDER BY t.telefone SEPARATOR ', ')
          FROM Telefones_Clientes t
         WHERE t.nif_cliente = c.nif) AS telefones_cliente,
       f.nome                 AS marcada_por,
       co.data_marcacao
  FROM Consultas AS co
  JOIN vw_veterinarios AS vv    ON vv.id_veterinario = co.id_veterinario
  JOIN Animais AS a             ON a.id_animal       = co.id_animal
  JOIN Clientes AS c            ON c.nif = a.nif_dono
  JOIN Funcionarios AS f        ON f.id_funcionario  = co.id_rececionista
 WHERE co.estado = 'agendada';

-- -----------------------------------------------------------------------------
-- V4. Valor a pagar por consulta                             (RM11, RC14)
-- Perfis: rececionista, direção.
-- Valor = preço da consulta (guardado na marcação) + soma(quantidade x preço
-- unitário) dos medicamentos receitados. Consultas sem receita: só o preço da
-- consulta (LEFT JOIN + COALESCE). Só faz sentido para consultas
-- realizadas ou pagas.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_valor_consulta AS
SELECT co.id_consulta,
       co.dia_consulta ,
       co.estado,
       co.id_animal,
       co.id_veterinario,
       e.id_especialidade,
       e.designacao                                                         AS especialidade,
       co.preco_consulta,
       COALESCE((SELECT SUM(p.quantidade * p.preco_unitario)FROM Prescricoes AS p
                WHERE p.id_receita = r.id_receita), 0.00)                           AS custo_medicamentos,
       co.preco_consulta + COALESCE((SELECT SUM(p.quantidade * p.preco_unitario) FROM Prescricoes AS p
                WHERE p.id_receita = r.id_receita), 0.00)                           AS valor_total,
       co.data_pagamento,
       co.metodo_pagamento
  FROM Consultas AS co
  JOIN Veterinarios AS v    ON v.id_funcionario   = co.id_veterinario
  JOIN Especialidades AS e  ON e.id_especialidade = v.id_especialidade
  LEFT JOIN Receitas AS r   ON r.id_consulta      = co.id_consulta
 WHERE co.estado IN ('realizada', 'paga')
 GROUP BY co.id_consulta, co.dia_consulta, co.estado, co.id_animal, co.id_veterinario,
          e.id_especialidade, e.designacao, co.preco_consulta,
          co.data_pagamento, co.metodo_pagamento;

-- -----------------------------------------------------------------------------
-- V5. Consultas realizadas por pagar                         (RM12)
-- Perfis: rececionista, direção.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_consultas_por_pagar AS
SELECT vc.id_consulta,
       vc.dia_consulta,
       DATEDIFF(CURDATE(), vc.dia_consulta) AS dias_em_divida,
       c.nome                AS cliente,
       c.nif                 AS nif_cliente,
       a.nome                AS animal,
       f.nome                AS veterinario,
       vc.especialidade,
       vc.valor_total        AS valor_em_divida
  FROM vw_valor_consulta AS vc
  JOIN Animais AS a       ON a.id_animal      = vc.id_animal
  JOIN Clientes AS c      ON c.nif     = a.nif_dono
  JOIN Funcionarios AS f  ON f.id_funcionario = vc.id_veterinario
 WHERE vc.estado = 'realizada';

-- -----------------------------------------------------------------------------
-- V6. Histórico clínico                                      (RM07)
-- Perfis: veterinário, rececionista (consulta), direção.
-- Uma linha por consulta realizada/paga e por medicamento receitado; as
-- consultas sem receita aparecem com as colunas do medicamento a NULL.
-- Não tem dados de pagamento nem de morada do cliente.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_historico_clinico AS
SELECT co.id_animal,
       a.nome               AS animal,
       co.id_consulta,
       co.dia_consulta,
       co.hora_inicio       AS hora_consulta,
       f.nome               AS veterinario,
       e.designacao         AS especialidade,
       co.motivo,
       co.peso_animal,
       co.relatorio,
       m.nome_comercial     AS medicamento,
       m.principio_ativo,
       p.quantidade,
       p.dose,
       p.frequencia,
       p.duracao
  FROM Consultas AS co
  JOIN Animais AS a          ON a.id_animal        = co.id_animal
  JOIN Veterinarios AS v     ON v.id_funcionario   = co.id_veterinario
  JOIN Funcionarios AS f     ON f.id_funcionario   = v.id_funcionario
  JOIN Especialidades AS e   ON e.id_especialidade = v.id_especialidade
  LEFT JOIN Receitas AS r    ON r.id_consulta      = co.id_consulta
  LEFT JOIN Prescricoes AS p ON p.id_receita       = r.id_receita
  LEFT JOIN Medicamentos AS m ON m.id_medicamento  = p.id_medicamento
 WHERE co.estado IN ('realizada', 'paga');

-- -----------------------------------------------------------------------------
-- V7. Stock de medicamentos                                  (RM08)
-- Perfis: todos (o armazém é o único que altera a tabela base).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_stock_medicamentos AS
SELECT m.id_medicamento,
       m.nome_comercial,
       m.principio_ativo,
       m.forma_farmaceutica,
       m.preco_atual,
       m.stock,
       m.stock_minimo,
       (m.stock < m.stock_minimo)          AS abaixo_minimo,
       GREATEST(m.stock_minimo - m.stock, 0) AS em_falta
  FROM Medicamentos AS m;

-- -----------------------------------------------------------------------------
-- V8. Medicamentos receitados, sem dados clínicos           (RM13, RC04)
-- Perfis: armazém, direção.
-- O armazém precisa de saber o que saiu e quando, mas não pode ver o animal,
-- o cliente nem o relatório (RC04, RGPD/RC19): a vista só expõe a data, o
-- medicamento e as quantidades.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_medicamentos_receitados AS
SELECT co.dia_consulta,
       r.id_consulta,
       m.id_medicamento,
       m.nome_comercial,
       m.forma_farmaceutica,
       p.quantidade,
       p.preco_unitario,
       p.quantidade * p.preco_unitario AS valor
  FROM Receitas AS r
  JOIN Prescricoes AS p ON p.id_receita      = r.id_receita
  JOIN Consultas AS co    ON co.id_consulta    = r.id_consulta
  JOIN Medicamentos AS m  ON m.id_medicamento  = p.id_medicamento;

-- -----------------------------------------------------------------------------
-- V9. Atividade e faturação por consulta, para a direção    (RM14)
-- Uma linha por consulta realizada ou paga, com veterinário e especialidade 
-- O período é filtrado na interrogação (as vistas não têm parâmetros).
-- "Faturado" = valor da consulta (pago ou ainda por pagar).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_faturacao AS
SELECT vc.id_consulta,
       vc.dia_consulta,
       vc.estado,
       vc.id_veterinario,
       f.nome              AS veterinario,
       vc.id_especialidade,
       vc.especialidade,
       vc.valor_total
  FROM vw_valor_consulta AS vc
  JOIN Funcionarios AS f ON f.id_funcionario = vc.id_veterinario;

-- -----------------------------------------------------------------------------
-- V10. Consultas canceladas, com quem e quando cancelou     (RM20, RC17)
-- Perfis: direção.
-- O utilizador e a data vêm do registo de auditoria. Se houver mais do que um
-- registo de cancelamento para a mesma consulta, fica o mais recente.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_consultas_canceladas AS
SELECT co.id_consulta,
       co.dia_consulta            AS data_consulta,
       co.hora_inicio             AS hora_consulta,
       a.nome                     AS animal,
       f.nome                     AS veterinario,
       co.motivo,
       au.utilizador              AS cancelada_por,
       au.data_hora               AS data_cancelamento,
       au.detalhe                 AS motivo_cancelamento
  FROM Consultas AS co
  JOIN Animais AS a       ON a.id_animal      = co.id_animal
  JOIN Funcionarios AS f  ON f.id_funcionario = co.id_veterinario
  LEFT JOIN Auditorias AS au
         ON au.tabela = 'Consultas'
        AND au.operacao = 'cancelamento'
        AND au.id_registo = co.id_consulta
        AND au.data_hora = (SELECT MAX(a2.data_hora)
                              FROM Auditorias AS a2
                             WHERE a2.tabela = 'Consultas'
                               AND a2.operacao = 'cancelamento'
                               AND a2.id_registo = co.id_consulta)
 WHERE co.estado = 'cancelada';

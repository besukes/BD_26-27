-- =============================================================================
-- VetCare — Testes dos gatilhos (sql/gatilhos/gatilhos.sql)
-- Correr depois do povoamento, das vistas e dos gatilhos. Corre numa transação
-- que termina em ROLLBACK. Mostra uma linha por teste e, se algum falhar,
-- termina com erro.
-- =============================================================================

USE VetCare;

DROP PROCEDURE IF EXISTS t_erro;
DROP PROCEDURE IF EXISTS t_igual;
DROP PROCEDURE IF EXISTS t_fim;
DROP TEMPORARY TABLE IF EXISTS t_resultado;

-- MEMORY: os resultados não se perdem com o ROLLBACK.
CREATE TEMPORARY TABLE t_resultado (
  n INT AUTO_INCREMENT PRIMARY KEY, teste VARCHAR(100), ok BOOLEAN, obtido VARCHAR(255)
) ENGINE = MEMORY;

DELIMITER $$
-- Corre p_sql e espera um erro que contenha p_mensagem.
CREATE PROCEDURE t_erro (IN p_teste VARCHAR(100), IN p_sql TEXT, IN p_mensagem VARCHAR(128))
BEGIN
  DECLARE v_msg VARCHAR(255) DEFAULT '(sem erro)';
  BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
    SET @t_sql = p_sql;
    PREPARE t_stmt FROM @t_sql;
    EXECUTE t_stmt;
  END;
  INSERT INTO t_resultado (teste, ok, obtido)
  VALUES (p_teste, LOCATE(p_mensagem, v_msg) > 0, v_msg);
END $$

CREATE PROCEDURE t_igual (IN p_teste VARCHAR(100), IN p_obtido VARCHAR(255), IN p_esperado VARCHAR(255))
BEGIN
  INSERT INTO t_resultado (teste, ok, obtido) VALUES (p_teste, p_obtido <=> p_esperado, p_obtido);
END $$

CREATE PROCEDURE t_fim ()
BEGIN
  SELECT n, teste, IF(ok, 'OK', 'FALHOU') AS resultado, obtido FROM t_resultado ORDER BY n;
  IF EXISTS (SELECT 1 FROM t_resultado WHERE NOT ok) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Há testes dos gatilhos que falharam.';
  END IF;
END $$
DELIMITER ;

START TRANSACTION;
SET @d = CURDATE() + INTERVAL 30 DAY;
SET @ins = 'INSERT INTO Consultas (dia_consulta, hora_inicio, motivo, id_animal, id_veterinario, id_rececionista, data_marcacao, preco_consulta) VALUES (@d, ';

SET @preco_teste =
  (SELECT preco
  FROM Veterinarios AS v
  INNER JOIN Especialidades AS e
    ON v.id_especialidade = e.id_especialidade
  WHERE v.id_funcionario = 3);


-- Preço guardado -------------------------------------------------------------
INSERT INTO Consultas (dia_consulta, hora_inicio, motivo, id_animal, id_veterinario, id_rececionista, data_marcacao, preco_consulta)
VALUES (@d, '09:00', 'Teste', 1, 3, 5, CURDATE(),@preco_teste);
SET @c = LAST_INSERT_ID();
CALL t_igual('Preço copiado da especialidade', (SELECT preco_consulta FROM Consultas WHERE id_consulta = @c), '45.00');

INSERT INTO Consultas (dia_consulta, hora_inicio, motivo, id_animal, id_veterinario, id_rececionista, data_marcacao, preco_consulta)
VALUES (@d, '17:00', 'Teste', 1, 3, 5, CURDATE(), 1.00);
CALL t_igual('Preço escrito à mão é ignorado', (SELECT preco_consulta FROM Consultas WHERE id_consulta = LAST_INSERT_ID()), '45.00');

SET @antes = (SELECT SUM(valor_total) FROM vw_valor_consulta);
SET @preco_2 = (SELECT preco
                FROM Veterinarios JOIN Especialidades
                      ON Veterinarios.id_especialidade = Especialidades.id_especialidade
                WHERE Veterinarios.id_funcionario = 2);
SET @preco_4 = (SELECT preco
                FROM Veterinarios JOIN Especialidades
                      ON Veterinarios.id_especialidade = Especialidades.id_especialidade
                WHERE Veterinarios.id_funcionario = 4);

UPDATE Especialidades SET preco = preco + 10;
CALL t_igual('Subir o preço não muda consultas antigas', (SELECT SUM(valor_total) FROM vw_valor_consulta), @antes);
CALL t_igual('Subir o preço não muda consultas agendadas', (SELECT preco_consulta FROM Consultas WHERE id_consulta = @c), '45.00');
CALL t_erro('Alterar o preço é recusado',
  'UPDATE Consultas SET preco_consulta = 1 WHERE id_consulta = @c', 'não pode ser alterado');

UPDATE Consultas SET id_veterinario = 4 WHERE id_consulta = @c;
CALL t_igual('Mudar de veterinário atualiza o preço', (SELECT preco_consulta FROM Consultas WHERE id_consulta = @c), '65.00');
CALL t_erro('Mudar o veterinário de consulta paga é recusado',
  'UPDATE Consultas SET id_veterinario = 2 WHERE id_consulta = 1', 'consulta agendada');
CALL t_erro('Veterinário que não existe',
  CONCAT(@ins, '''12:20'', ''Teste'', 2, 8, 5, CURDATE(), 1)'), 'não existe');

-- Marcações ------------------------------------------------------------------
CALL t_erro('Veterinário ocupado',
  CONCAT(@ins, '''09:00'', ''Teste'', 2, 4, 5, CURDATE(), @preco_4)'), 'veterinário não está livre');
CALL t_erro('Animal ocupado',
  CONCAT(@ins, '''09:00'', ''Teste'', 1, 2, 5, CURDATE(),@preco_2)'), 'animal já possui');
CALL t_erro('Marcada por um veterinário',
  CONCAT(@ins, '''10:00'', ''Teste'', 2, 2, 1, CURDATE(), @preco_2)'), 'rececionista');
CALL t_erro('Marcada pelo armazém',
  CONCAT(@ins, '''10:00'', ''Teste'', 2, 2, 8, CURDATE(), @preco_2)'), 'rececionista');
CALL t_erro('Trocar para quem não é rececionista',
  'UPDATE Consultas SET id_rececionista = 8 WHERE id_consulta = @c', 'rececionista');
CALL t_erro('Consulta nova já paga',
  'INSERT INTO Consultas (dia_consulta, hora_inicio, motivo, estado, peso_animal, relatorio, id_animal, id_veterinario, id_rececionista, data_marcacao, data_pagamento, metodo_pagamento) VALUES (@d, ''12:00'', ''Teste'', ''paga'', 1, ''x'', 2, 2, 5, CURDATE(), CURDATE(), ''mbway'')',
  'estado agendada');

INSERT INTO Consultas (dia_consulta, hora_inicio, motivo, id_animal, id_veterinario, id_rececionista, data_marcacao , preco_consulta)
VALUES (@d, '14:30', 'Teste', 2, 4, 6, CURDATE(), @preco_4);
SET @c2 = LAST_INSERT_ID();
CALL t_erro('Reagendar para hora ocupada',
  'UPDATE Consultas SET hora_inicio = ''09:00'' WHERE id_consulta = @c2', 'veterinário não está livre');
UPDATE Consultas SET motivo = 'Outro motivo' WHERE id_consulta = @c2;
CALL t_igual('Alterar o motivo não choca consigo própria', (SELECT motivo FROM Consultas WHERE id_consulta = @c2), 'Outro motivo');

UPDATE Consultas SET hora_inicio = '14:40' WHERE id_consulta = @c2;
CALL t_igual('Adiar 10 minutos não choca consigo própria', (SELECT hora_inicio FROM Consultas WHERE id_consulta = @c2), '14:40:00');
CALL t_erro('Animal ainda na consulta de ortopedia (40 min)',
  CONCAT(@ins, '''15:10'', ''Teste'', 2, 1, 5, CURDATE(), 1)'), 'animal já possui');

-- Cancelamento ---------------------------------------------------------------
SET @motivo_cancelamento = 'Cliente desistiu';
UPDATE Consultas SET estado = 'cancelada' WHERE id_consulta = @c;
CALL t_igual('Cancelamento na auditoria, com utilizador e motivo',
  (SELECT CONCAT(cancelada_por, '|', motivo_cancelamento) FROM vw_consultas_canceladas WHERE id_consulta = @c),
  CONCAT(USER(), '|Cliente desistiu'));
UPDATE Consultas SET hora_inicio = '09:00' WHERE id_consulta = @c2;
CALL t_igual('Consulta cancelada liberta o horário', (SELECT hora_inicio FROM Consultas WHERE id_consulta = @c2), '09:00:00');
CALL t_erro('Reativar a cancelada com o horário já ocupado',
  'UPDATE Consultas SET estado = ''agendada'' WHERE id_consulta = @c', 'veterinário não está livre');
UPDATE Consultas SET motivo = 'x' WHERE id_consulta = @c;
CALL t_igual('Cancelamento registado uma só vez',
  (SELECT COUNT(*) FROM Auditorias WHERE tabela = 'Consultas' AND operacao = 'cancelamento' AND id_registo = @c), '1');
UPDATE Consultas SET estado = 'cancelada' WHERE id_consulta = @c2;
CALL t_igual('O motivo não passa para o cancelamento seguinte',
  (SELECT COUNT(*) FROM Auditorias WHERE id_registo = @c2 AND operacao = 'cancelamento' AND detalhe IS NULL), '1');

-- Receita --------------------------------------------------------------------
-- A consulta 22 está realizada, custa 30.00 e não tem receita.
INSERT INTO Receitas (id_consulta) VALUES (22);
INSERT INTO Prescricoes (id_receita, id_medicamento, quantidade, dose, frequencia, duracao, preco_unitario)
VALUES (LAST_INSERT_ID(), 1, 2, '1 comprimido', 'dose única', 1, 8.50);
CALL t_igual('A receita não muda o preço da consulta, só o total',
  (SELECT CONCAT(preco_consulta, '|', valor_total) FROM vw_valor_consulta WHERE id_consulta = 22), '30.00|47.00');

-- Pagamento ------------------------------------------------------------------
UPDATE Consultas co JOIN vw_valor_consulta vc ON vc.id_consulta = co.id_consulta
   SET co.estado = 'paga', co.data_pagamento = CURDATE(), co.metodo_pagamento = 'mbway'
 WHERE co.id_consulta = 17;
CALL t_igual('Pagamento na auditoria',
  (SELECT detalhe FROM Auditorias WHERE id_registo = 17 AND operacao = 'pagamento'), 'Pagamento de 120.90 (mbway)');
UPDATE Consultas SET metodo_pagamento = 'numerario' WHERE id_consulta = 17;
CALL t_igual('Alteração de um pagamento na auditoria',
  (SELECT detalhe LIKE 'Pagamento alterado: 120.90 (mbway%numerario%' FROM Auditorias
    WHERE id_registo = 17 AND operacao = 'pagamento' ORDER BY id_auditoria DESC LIMIT 1),
    '1');
UPDATE Consultas SET estado = 'realizada', data_pagamento = NULL, metodo_pagamento = NULL
 WHERE id_consulta = 17;
CALL t_igual('Anulação de um pagamento na auditoria',
  (SELECT detalhe FROM Auditorias WHERE id_registo = 17 AND operacao = 'pagamento' ORDER BY id_auditoria DESC LIMIT 1),
  'Pagamento anulado: 120.90 (numerario)');

-- Stock ----------------------------------------------------------------------
UPDATE Medicamentos SET stock = stock + 50 WHERE id_medicamento = 10;
CALL t_igual('Entrada de stock na auditoria',
  (SELECT detalhe FROM Auditorias WHERE tabela = 'Medicamentos' AND id_registo = 10 ORDER BY id_auditoria DESC LIMIT 1),
  'Entrada de 50 unidade(s): stock de 4 para 54');
UPDATE Medicamentos SET stock = stock - 3 WHERE id_medicamento = 10;
CALL t_igual('Saída de stock na auditoria',
  (SELECT detalhe FROM Auditorias WHERE tabela = 'Medicamentos' AND id_registo = 10 ORDER BY id_auditoria DESC LIMIT 1),
  'Saída de 3 unidade(s): stock de 54 para 51');
UPDATE Medicamentos SET preco_atual = 28 WHERE id_medicamento = 10;
CALL t_igual('Mudar só o preço do medicamento não gera registo',
  (SELECT COUNT(*) FROM Auditorias WHERE tabela = 'Medicamentos' AND id_registo = 10), '2');

-- Nada se apaga (RC16): as chaves estrangeiras recusam apagar o que tem histórico.
CALL t_erro('Apagar um cliente com animais é recusado',
  'DELETE FROM Clientes WHERE nif = ''234567891''', 'foreign key constraint');
CALL t_erro('Apagar uma consulta com receita é recusado',
  'DELETE FROM Consultas WHERE id_consulta = 1', 'foreign key constraint');
CALL t_erro('Apagar um medicamento já receitado é recusado',
  'DELETE FROM Medicamentos WHERE id_medicamento = 8', 'foreign key constraint');

ROLLBACK;
CALL t_fim();
DROP PROCEDURE t_erro;
DROP PROCEDURE t_igual;
DROP PROCEDURE t_fim;

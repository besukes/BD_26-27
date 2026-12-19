-- =============================================================================
-- VetCare — Testes dos procedimentos, funções e gatilhos (5.8)
-- Corre depois de todos os outros scripts (sql/testes/testar.sh faz isso). Altera os dados de teste, por
-- isso é o último script: para repetir, voltar a correr testar.sh, que cria a
-- BD de raiz.
--
-- Cada teste fica numa linha da tabela _t_resultado:
--   _t_ok(nome, condição)               a condição tem de ser verdadeira;
--   _t_erro(nome, instrução, mensagem)  a instrução tem de falhar com um erro
--                                       cuja mensagem contém o texto dado.
-- No fim mostra os resultados e, se algum falhou, termina com erro.
-- As datas das marcações são relativas a hoje, para o script não envelhecer.
-- =============================================================================

USE VetCare;

DROP TABLE IF EXISTS _t_resultado;
CREATE TABLE _t_resultado (
  n       INT AUTO_INCREMENT PRIMARY KEY,
  teste   VARCHAR(150) NOT NULL,
  ok      BOOLEAN      NOT NULL,
  detalhe VARCHAR(300) NULL
);

DROP PROCEDURE IF EXISTS _t_ok;
DROP PROCEDURE IF EXISTS _t_erro;
DROP PROCEDURE IF EXISTS _t_fim;

DELIMITER $$
CREATE PROCEDURE _t_ok(IN p_teste VARCHAR(150), IN p_cond BOOLEAN)
BEGIN
  INSERT INTO _t_resultado (teste, ok, detalhe)
  VALUES (p_teste, COALESCE(p_cond, FALSE), IF(p_cond IS NULL, 'condição NULL', NULL));
END$$

CREATE PROCEDURE _t_erro(IN p_teste VARCHAR(150), IN p_sql TEXT, IN p_espera VARCHAR(200))
BEGIN
  DECLARE v_msg TEXT DEFAULT NULL;
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;

  SET @_t_sql = p_sql;
  PREPARE _t_s FROM @_t_sql;
  EXECUTE _t_s;
  DEALLOCATE PREPARE _t_s;

  INSERT INTO _t_resultado (teste, ok, detalhe)
  VALUES (p_teste,
          v_msg IS NOT NULL AND v_msg LIKE CONCAT('%', p_espera, '%'),
          LEFT(COALESCE(v_msg, 'não deu erro'), 300));
END$$

CREATE PROCEDURE _t_fim()
BEGIN
  DECLARE v_falhas INT;
  DECLARE v_msg VARCHAR(100);
  SELECT COUNT(*) INTO v_falhas FROM _t_resultado WHERE NOT ok;
  IF v_falhas > 0 THEN
    SET v_msg = CONCAT(v_falhas, ' teste(s) da 5.8 falharam.');
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;
END$$
DELIMITER ;

SET @d = CURDATE() + INTERVAL 30 DAY;           -- dia livre no futuro
SET @aud0 = (SELECT MAX(id_auditoria) FROM Auditoria);

-- =============================================================================
-- Funções
-- =============================================================================
CALL _t_ok('F1 valor da consulta 17 = 45 + 30x2,10 + 12,90 = 120,90',
           fn_valor_consulta(17) = 120.90);
CALL _t_ok('F1 consulta sem receita = só o preço da especialidade (30)',
           fn_valor_consulta(5) = 30.00);
CALL _t_ok('F1 consulta inexistente devolve NULL', fn_valor_consulta(999) IS NULL);
CALL _t_ok('F1 igual à vista vw_valor_consulta em todas as consultas',
           (SELECT COUNT(*) FROM vw_valor_consulta
             WHERE fn_valor_consulta(id_consulta) <> valor_total) = 0);

CALL _t_ok('F2 veterinário 1 ocupado em 21/12 às 09:00 (consulta 23)',
           NOT fn_horario_livre(1, 1, '2026-12-21', '09:00', NULL));
CALL _t_ok('F2 animal 7 ocupado em 21/12 às 09:00, mesmo com outro veterinário',
           NOT fn_horario_livre(4, 7, '2026-12-21', '09:00', NULL));
CALL _t_ok('F2 ao reagendar, a própria consulta não conta',
           fn_horario_livre(1, 7, '2026-12-21', '09:00', 23));
CALL _t_ok('F2 consulta cancelada não ocupa o horário (consulta 29)',
           fn_horario_livre(3, 2, '2026-12-22', '14:00', NULL));

CALL _t_ok('F3 dívida da Marta (cliente 1) = 120,90 + 42,60 = 163,50',
           fn_divida_cliente(1) = 163.50);
CALL _t_ok('F3 cliente sem dívida = 0', fn_divida_cliente(5) = 0);
CALL _t_ok('F3 igual à vista vw_consultas_por_pagar para todos os clientes',
           (SELECT COUNT(*) FROM Cliente c
             WHERE fn_divida_cliente(c.id_cliente) <>
                   (SELECT COALESCE(SUM(valor_em_divida), 0)
                      FROM vw_consultas_por_pagar p WHERE p.id_cliente = c.id_cliente)) = 0);

-- =============================================================================
-- P1 Agendar (RM02, RC10)
-- =============================================================================
CALL sp_agendar_consulta(9, 2, 6, @d, '10:00', 'Vacinação', @c1);
CALL _t_ok('P1 consulta agendada, marcada hoje',
           (SELECT estado = 'agendada' AND data_marcacao = CURDATE()
              FROM Consulta WHERE id_consulta = @c1));

SET @sql = CONCAT('CALL sp_agendar_consulta(8, 2, 6, ''', @d, ''', ''10:00'', ''X'', @x)');
CALL _t_erro('P1 RC10 veterinário ocupado', @sql, 'já têm uma consulta');
SET @sql = CONCAT('CALL sp_agendar_consulta(9, 1, 6, ''', @d, ''', ''10:00'', ''X'', @x)');
CALL _t_erro('P1 RC10 animal ocupado com outro veterinário', @sql, 'já têm uma consulta');
CALL _t_erro('P1 não aceita datas no passado',
             'CALL sp_agendar_consulta(9, 2, 6, ''2026-01-05'', ''10:00'', ''X'', @x)', 'passado');
SET @sql = CONCAT('CALL sp_agendar_consulta(11, 2, 6, ''', @d, ''', ''15:00'', ''X'', @x)');
CALL _t_erro('P1 animal inativo (Thor)', @sql, 'inativo');
SET @sql = CONCAT('CALL sp_agendar_consulta(9, 2, 1, ''', @d, ''', ''15:00'', ''X'', @x)');
CALL _t_erro('P1 quem marca tem de ser rececionista', @sql, 'rececionista');
SET @sql = CONCAT('CALL sp_agendar_consulta(9, 5, 6, ''', @d, ''', ''15:00'', ''X'', @x)');
CALL _t_erro('P1 veterinário inexistente', @sql, 'Veterinário inexistente');

SET @sql = CONCAT('INSERT INTO Consulta (data, hora, motivo, id_animal, id_veterinario, ',
                  'id_rececionista, data_marcacao) VALUES (''', @d, ''', ''10:00'', ''X'', 8, 2, 6, CURDATE())');
CALL _t_erro('G1 INSERT direto também respeita RC10', @sql, 'já têm uma consulta');
SET @sql = CONCAT('INSERT INTO Consulta (data, hora, motivo, estado, peso, relatorio, id_animal, ',
                  'id_veterinario, id_rececionista, data_marcacao) VALUES (''', @d,
                  ''', ''16:00'', ''X'', ''realizada'', 5, ''ok'', 8, 2, 6, CURDATE())');
CALL _t_erro('G1 consulta nova tem de começar agendada', @sql, 'estado agendada');

-- =============================================================================
-- P2 Reagendar
-- =============================================================================
CALL sp_agendar_consulta(10, 2, 7, @d, '12:00', 'Check-up', @c2);
CALL sp_reagendar_consulta(@c1, @d, '11:00');
CALL _t_ok('P2 consulta reagendada para as 11:00',
           (SELECT hora = '11:00:00' FROM Consulta WHERE id_consulta = @c1));
CALL _t_ok('P2 reagendamento registado na auditoria',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0
                    AND tabela = 'Consulta' AND id_registo = @c1 AND operacao = 'reagendamento'));
SET @sql = CONCAT('CALL sp_reagendar_consulta(', @c1, ', ''', @d, ''', ''12:00'')');
CALL _t_erro('P2 RC10 novo horário ocupado pelo mesmo veterinário', @sql, 'já têm uma consulta');
SET @sql = CONCAT('CALL sp_reagendar_consulta(29, ''', @d, ''', ''17:00'')');
CALL _t_erro('P2 consulta cancelada não se reagenda', @sql, 'Só se pode reagendar');
CALL _t_erro('G2 consulta realizada não muda de data',
             'UPDATE Consulta SET data = data + INTERVAL 1 DAY WHERE id_consulta = 18',
             'Só uma consulta agendada pode mudar');

-- =============================================================================
-- P3 Cancelar (RC16, RC17, RM20)
-- =============================================================================
CALL sp_cancelar_consulta(@c2, 'Cliente vai estar fora');
CALL _t_ok('P3 consulta fica cancelada (não é apagada)',
           (SELECT estado = 'cancelada' FROM Consulta WHERE id_consulta = @c2));
CALL _t_ok('P3 cancelamento na auditoria, com motivo e utilizador',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0
                    AND id_registo = @c2 AND operacao = 'cancelamento'
                    AND detalhe = 'Cliente vai estar fora' AND utilizador = USER()));
CALL _t_ok('P3 aparece na vista das canceladas (RM20)',
           (SELECT motivo_cancelamento = 'Cliente vai estar fora'
              FROM vw_consultas_canceladas WHERE id_consulta = @c2));
CALL _t_ok('P3 variável do motivo limpa depois do cancelamento',
           @vc_motivo_cancelamento IS NULL);
SET @sql = CONCAT('CALL sp_cancelar_consulta(', @c2, ', ''outra vez'')');
CALL _t_erro('P3 não se cancela duas vezes', @sql, 'Só se pode cancelar');
SET @sql = CONCAT('UPDATE Consulta SET estado = ''agendada'' WHERE id_consulta = ', @c2);
CALL _t_erro('G2 cancelada é estado final', @sql, 'não permitida');
CALL sp_agendar_consulta(8, 2, 7, @d, '12:00', 'Check-up', @c3);
CALL _t_ok('P3 o horário de uma consulta cancelada fica livre', @c3 IS NOT NULL);

-- =============================================================================
-- P4 Registar resultado (RM05)
-- =============================================================================
SET @sql = CONCAT('CALL sp_registar_resultado(', @c1, ', 0, ''ok'')');
CALL _t_erro('P4 peso tem de ser > 0', @sql, 'obrigatórios');
SET @sql = CONCAT('UPDATE Consulta SET estado = ''paga'' WHERE id_consulta = ', @c1);
CALL _t_erro('G2 agendada não passa diretamente a paga', @sql, 'não permitida');
-- Para registar o resultado, a consulta tem de já ter acontecido: usa-se a
-- consulta 26 do povoamento (agendada).
CALL sp_registar_resultado(26, 13.30, 'Entorse resolvida. Alta.');
CALL _t_ok('P4 consulta 26 passa a realizada com peso e relatório',
           (SELECT estado = 'realizada' AND peso = 13.30 FROM Consulta WHERE id_consulta = 26));
CALL _t_erro('P4 não se regista o resultado duas vezes',
             'CALL sp_registar_resultado(26, 13, ''x'')', 'consulta agendada');

-- =============================================================================
-- P5 Passar receita — transação (RM06, RC11, RC12, RC13)
-- Consulta 26: veterinário 4 (ortopedia, 55 €). Stocks iniciais: Rimadyl (6)
-- 15, Amoxiclav (3) 200, Milbemax (1) 40, Metacam (4) 6.
-- =============================================================================
SET @aud1 = (SELECT MAX(id_auditoria) FROM Auditoria);
CALL sp_passar_receita(26,
  '[{"medicamento": 6, "quantidade": 5,  "dose": "1 comprimido",   "frequencia": "de 24 em 24 h", "duracao": 5},
    {"medicamento": 3, "quantidade": 10, "dose": "1/2 comprimido", "frequencia": "de 12 em 12 h", "duracao": 5}]');
CALL _t_ok('P5 receita com 2 medicamentos gravada',
           (SELECT COUNT(*) FROM Receita WHERE id_consulta = 26) = 2);
CALL _t_ok('P5 RC12 stock baixou: Rimadyl 15 -> 10 e Amoxiclav 200 -> 190',
           (SELECT stock FROM Medicamento WHERE id_medicamento = 6) = 10
       AND (SELECT stock FROM Medicamento WHERE id_medicamento = 3) = 190);
CALL _t_ok('P5 preço unitário = preço atual do medicamento (RD14)',
           (SELECT preco_unitario FROM Receita WHERE id_consulta = 26 AND id_medicamento = 6) = 1.20);
CALL _t_ok('P5 RC17 duas saídas de stock na auditoria, com a consulta',
           (SELECT COUNT(*) FROM Auditoria WHERE id_auditoria > @aud1 AND operacao = 'stock'
               AND detalhe LIKE 'Saída de %(receita da consulta 26)%') = 2);

-- RC13: o 1.º medicamento tem stock, o 2.º não. Nada pode ficar gravado.
SET @aud2 = (SELECT MAX(id_auditoria) FROM Auditoria);
CALL _t_erro('P5 RC12 stock insuficiente no 2.º medicamento',
  'CALL sp_passar_receita(22, ''[{"medicamento": 1, "quantidade": 2, "dose": "1", "frequencia": "única", "duracao": 1},
                                 {"medicamento": 4, "quantidade": 100, "dose": "1", "frequencia": "única", "duracao": 1}]'')',
  'Stock insuficiente');
CALL _t_ok('P5 RC13 ROLLBACK: a linha do 1.º medicamento não ficou gravada',
           NOT EXISTS (SELECT 1 FROM Receita WHERE id_consulta = 22));
CALL _t_ok('P5 RC13 ROLLBACK: o stock do 1.º medicamento voltou a 40',
           (SELECT stock FROM Medicamento WHERE id_medicamento = 1) = 40);
CALL _t_ok('P5 RC13 ROLLBACK: a auditoria da saída também foi desfeita',
           (SELECT MAX(id_auditoria) FROM Auditoria) = @aud2);
CALL _t_erro('P5 medicamento inexistente desfaz a receita',
  'CALL sp_passar_receita(22, ''[{"medicamento": 1, "quantidade": 2, "dose": "1", "frequencia": "única", "duracao": 1},
                                 {"medicamento": 99, "quantidade": 1, "dose": "1", "frequencia": "única", "duracao": 1}]'')',
  'inexistente');
CALL _t_ok('P5 ... e o stock do Milbemax continua a 40',
           (SELECT stock FROM Medicamento WHERE id_medicamento = 1) = 40);
CALL _t_erro('P5 RC11 no máximo uma receita por consulta',
  'CALL sp_passar_receita(26, ''[{"medicamento": 1, "quantidade": 1, "dose": "1", "frequencia": "única", "duracao": 1}]'')',
  'já tem receita');
CALL _t_erro('P5 RC11 não se receita numa consulta agendada',
  'CALL sp_passar_receita(24, ''[{"medicamento": 1, "quantidade": 1, "dose": "1", "frequencia": "única", "duracao": 1}]'')',
  'consulta realizada');
CALL _t_erro('P5 RD13 receita vazia', 'CALL sp_passar_receita(22, ''[]'')', 'pelo menos um');
CALL _t_erro('G6 INSERT direto numa consulta paga também é recusado',
  'INSERT INTO Receita VALUES (21, 1, 1, ''1'', ''única'', 1, 8.50)', 'consulta realizada');
CALL _t_erro('G6 INSERT direto sem stock suficiente',
  'INSERT INTO Receita VALUES (22, 4, 50, ''1'', ''única'', 1, 18.75)', 'Stock insuficiente');
CALL _t_erro('G8 receita não se altera',
  'UPDATE Receita SET quantidade = 1 WHERE id_consulta = 26', 'não pode ser alterada');
CALL _t_erro('G9 receita não se apaga',
  'DELETE FROM Receita WHERE id_consulta = 26', 'não pode ser apagada');

-- =============================================================================
-- P6 Registar pagamento (RM10, RC14, RC15)
-- Consulta 26 = 55 + 5x1,20 + 10x0,90 = 70,00.
-- =============================================================================
CALL sp_registar_pagamento(26, 'mbway', @valor);
CALL _t_ok('P6 valor calculado = 70,00', @valor = 70.00);
CALL _t_ok('P6 consulta paga com o valor calculado',
           (SELECT estado = 'paga' AND valor_pago = 70.00 AND data_pagamento = CURDATE()
              FROM Consulta WHERE id_consulta = 26));
CALL _t_ok('P6 RC17 pagamento na auditoria',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0 AND id_registo = 26
                    AND operacao = 'pagamento' AND detalhe = 'Pagamento de 70.00 (mbway)'));
CALL _t_erro('P6 RC15 não se paga duas vezes',
             'CALL sp_registar_pagamento(26, ''mbway'', @x)', 'realizada');
CALL _t_erro('P6 RC15 consulta agendada não se paga',
             'CALL sp_registar_pagamento(24, ''mbway'', @x)', 'realizada');
CALL _t_erro('P6 método de pagamento inválido',
             'CALL sp_registar_pagamento(22, ''cheque'', @x)', 'Método');

-- RC14: mesmo com um UPDATE direto, o valor escrito à mão é substituído.
UPDATE Consulta SET estado = 'paga', valor_pago = 1.00,
                    data_pagamento = CURDATE(), metodo_pagamento = 'numerario'
 WHERE id_consulta = 18;
CALL _t_ok('G2 RC14 valor escrito à mão (1,00) substituído pelo calculado (42,60)',
           (SELECT valor_pago FROM Consulta WHERE id_consulta = 18) = 42.60);

UPDATE Consulta SET metodo_pagamento = 'multibanco' WHERE id_consulta = 26;
CALL _t_ok('G3 RC17 alteração de um pagamento fica na auditoria',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0 AND id_registo = 26
                    AND operacao = 'alteracao pagamento' AND detalhe LIKE '%mbway%multibanco%'));
CALL _t_erro('G2 RC15 paga não volta a realizada',
             'UPDATE Consulta SET estado = ''realizada'', valor_pago = NULL, data_pagamento = NULL, metodo_pagamento = NULL WHERE id_consulta = 26',
             'não permitida');
CALL _t_erro('G2 relatório de uma consulta paga já não muda',
             'UPDATE Consulta SET relatorio = ''alterado'' WHERE id_consulta = 26', 'paga');

-- =============================================================================
-- P7 Entrada de stock (RM09, RC17)
-- =============================================================================
CALL sp_entrada_stock(4, 50);
CALL _t_ok('P7 Metacam 6 -> 56', (SELECT stock FROM Medicamento WHERE id_medicamento = 4) = 56);
CALL _t_ok('P7 RC17 entrada na auditoria',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0 AND tabela = 'Medicamento'
                    AND id_registo = 4 AND operacao = 'stock'
                    AND detalhe = 'Entrada de 50 unidade(s) (entrada em armazém): 6 -> 56'));
CALL _t_erro('P7 quantidade tem de ser > 0', 'CALL sp_entrada_stock(4, 0)', 'maior do que zero');
CALL _t_erro('P7 medicamento inexistente', 'CALL sp_entrada_stock(999, 5)', 'inexistente');
CALL _t_erro('RC09 stock nunca fica negativo (CHECK)',
             'UPDATE Medicamento SET stock = -1 WHERE id_medicamento = 4', 'ck_med_stock');
UPDATE Medicamento SET preco_atual = 19.50 WHERE id_medicamento = 4;
CALL _t_ok('G10 mudança de preço fica na auditoria',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_auditoria > @aud0 AND id_registo = 4
                    AND operacao = 'preco' AND detalhe = 'Preço 18.75 -> 19.50'));

-- =============================================================================
-- P8 Inativar animal — transação (RC16)
-- Simba (10) tem a consulta 28 agendada.
-- =============================================================================
CALL sp_inativar_animal(10, 'mudou de cidade', @n);
CALL _t_ok('P8 animal inativo', (SELECT estado FROM Animal WHERE id_animal = 10) = 'inativo');
CALL _t_ok('P8 consultas agendadas canceladas (1)',
           @n = 1 AND (SELECT estado FROM Consulta WHERE id_consulta = 28) = 'cancelada');
CALL _t_ok('P8 cancelamento auditado com o motivo',
           EXISTS (SELECT 1 FROM Auditoria WHERE id_registo = 28 AND operacao = 'cancelamento'
                    AND detalhe = 'Animal inativado: mudou de cidade'));
CALL _t_erro('P8 não se inativa duas vezes',
             'CALL sp_inativar_animal(10, ''x'', @n)', 'já está inativo');

-- =============================================================================
-- Nada se apaga (RC16, RC17)
-- =============================================================================
CALL _t_erro('G4 consultas não se apagam', 'DELETE FROM Consulta WHERE id_consulta = 1', 'não se apagam');
CALL _t_erro('G5 animais não se apagam', 'DELETE FROM Animal WHERE id_animal = 11', 'não se apagam');
CALL _t_erro('G11 auditoria não se altera',
             'UPDATE Auditoria SET utilizador = ''x'' WHERE id_auditoria = 1', 'não pode ser alterado');
CALL _t_erro('G12 auditoria não se apaga',
             'DELETE FROM Auditoria WHERE id_auditoria = 1', 'não pode ser apagado');

-- =============================================================================
-- Resultados
-- =============================================================================
SELECT n, IF(ok, 'ok', 'FALHOU') AS resultado, teste, detalhe
  FROM _t_resultado ORDER BY n;

SELECT COUNT(*) AS testes, SUM(ok) AS passaram, SUM(NOT ok) AS falharam
  FROM _t_resultado;

SELECT id_auditoria, tabela, id_registo, operacao, detalhe
  FROM Auditoria WHERE id_auditoria > @aud0 ORDER BY id_auditoria;

CALL _t_fim();

DROP PROCEDURE _t_ok;
DROP PROCEDURE _t_erro;
DROP PROCEDURE _t_fim;
DROP TABLE _t_resultado;

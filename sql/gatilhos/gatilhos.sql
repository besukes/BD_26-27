-- =============================================================================
-- VetCare — Gatilhos (marcações, preço da consulta e auditoria)
-- Correr depois do povoamento: o povoamento carrega o histórico (consultas já
-- pagas ou canceladas e a respetiva auditoria), que estes gatilhos recusariam
-- ou voltariam a registar.
-- Autor(es):
-- =============================================================================

USE VetCare;

DROP TRIGGER   IF EXISTS tg_consulta_antes_inserir;
DROP TRIGGER   IF EXISTS tg_consulta_antes_alterar;
DROP TRIGGER   IF EXISTS tg_consulta_auditoria;
DROP TRIGGER   IF EXISTS tg_medicamento_auditoria;
DROP PROCEDURE IF EXISTS sp_validar_rececionista;
DROP PROCEDURE IF EXISTS sp_validar_horario;

DELIMITER $$

-- -----------------------------------------------------------------------------
-- Validações usadas pelos dois gatilhos BEFORE de Consulta.
-- -----------------------------------------------------------------------------

-- RD11: quem marca a consulta tem de ser um rececionista.
CREATE PROCEDURE sp_validar_rececionista (IN p_id_funcionario INT)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Funcionarios AS f
                  WHERE f.id_funcionario = p_id_funcionario
                    AND f.funcao = 'rececionista'
                )
  THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A consulta tem de ser marcada por um rececionista.';
  END IF;
END $$


-- -----------------------------------------------------------------------------
-- G1. Marcar uma consulta (RD11, RC10, RC14).
-- O preço é copiado da especialidade do veterinário, mesmo que o INSERT traga
-- outro valor. A consulta entra sempre como 'agendada', para que o cancelamento
-- e o pagamento sejam alterações e fiquem na auditoria (G3).
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_inserir
BEFORE INSERT ON Consultas FOR EACH ROW
BEGIN
  DECLARE v_preco DECIMAL(8,2);

  IF NEW.estado <> 'agendada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta nova tem de entrar no estado agendada.';
  END IF;

  CALL sp_validar_rececionista(NEW.id_rececionista);
  CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                          NEW.dia_consulta, NEW.hora_inicio);

  SELECT e.preco INTO v_preco
    FROM Veterinarios AS v
    JOIN Especialidades AS e
      ON e.id_especialidade = v.id_especialidade
   WHERE v.id_funcionario = NEW.id_veterinario;
  IF v_preco IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
  END IF;
  SET NEW.preco_consulta = v_preco;
END $$

-- -----------------------------------------------------------------------------
-- G2. Alterar uma consulta: as mesmas regras, só quando muda o que elas validam.
-- O preço fica fixo desde a marcação. Só muda se a consulta passar para outro
-- veterinário, e nesse caso é o da especialidade do novo. Os medicamentos da
-- receita não entram aqui: o total é calculado pela vista vw_valor_consulta.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_alterar
BEFORE UPDATE ON Consultas FOR EACH ROW
BEGIN
  DECLARE v_preco DECIMAL(8,2);

  IF NEW.id_rececionista <> OLD.id_rececionista THEN
    CALL sp_validar_rececionista(NEW.id_rececionista);
  END IF;

  -- Antes de validar o horário, para o erro dizer a causa certa.
  IF NEW.id_veterinario <> OLD.id_veterinario AND OLD.estado <> 'agendada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode mudar o veterinário de uma consulta agendada.';
  END IF;

  IF NEW.estado <> 'cancelada'
     AND (OLD.estado = 'cancelada'
          OR NEW.dia_consulta <> OLD.dia_consulta OR NEW.hora_inicio <> OLD.hora_inicio
          OR NEW.id_veterinario <> OLD.id_veterinario
          OR NEW.id_animal <> OLD.id_animal) THEN
    CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                            NEW.dia_consulta, NEW.hora_inicio);
  END IF;

  IF NEW.id_veterinario <> OLD.id_veterinario THEN
    SELECT e.preco INTO v_preco
      FROM Veterinarios AS v
      JOIN Especialidades AS e
        ON e.id_especialidade = v.id_especialidade
     WHERE v.id_funcionario = NEW.id_veterinario;
    IF v_preco IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
    END IF;
    SET NEW.preco_consulta = v_preco;
  ELSEIF NEW.preco_consulta <> OLD.preco_consulta THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O preço de uma consulta marcada não pode ser alterado.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- G3. Auditoria dos cancelamentos e dos pagamentos (RC17, RM20).
-- USER() é quem está ligado à BD; CURRENT_USER() daria, dentro de um gatilho,
-- o utilizador que o criou.
-- O motivo do cancelamento é opcional e passa-se numa variável de sessão:
--   SET @motivo_cancelamento = 'Cliente pediu para desmarcar';
--   UPDATE Consulta SET estado = 'cancelada' WHERE id_consulta = 23;
-- O gatilho limpa a variável, para o motivo não passar para o cancelamento seguinte.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_auditoria
AFTER UPDATE ON Consultas FOR EACH ROW
BEGIN
  DECLARE v_valor DECIMAL(10,2);

  IF NEW.estado = 'cancelada' AND OLD.estado <> 'cancelada' THEN
    INSERT INTO Auditorias (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consultas', NEW.id_consulta, 'cancelamento',
            LEFT(@motivo_cancelamento, 255), USER());
    SET @motivo_cancelamento = NULL;
  END IF;

  IF NOT (NEW.data_pagamento   <=> OLD.data_pagamento
          AND NEW.metodo_pagamento <=> OLD.metodo_pagamento) THEN
    -- Valor pago = preço da consulta + medicamentos da receita (0 se não houver).
    SET v_valor = NEW.preco_consulta + fn_get_preco_medicamentos(
      (SELECT r.id_receita FROM Receitas AS r WHERE r.id_consulta = NEW.id_consulta));

    INSERT INTO Auditorias (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consultas', NEW.id_consulta, 'pagamento',
            CASE
              WHEN OLD.metodo_pagamento IS NULL THEN
                CONCAT('Pagamento de ', v_valor, ' (', NEW.metodo_pagamento, ')')
              WHEN NEW.metodo_pagamento IS NULL THEN
                CONCAT('Pagamento anulado: ', v_valor, ' (', OLD.metodo_pagamento, ')')
              ELSE
                CONCAT('Pagamento alterado: ', v_valor,
                       ' (', OLD.metodo_pagamento, ', ', OLD.data_pagamento, ') para (',
                       NEW.metodo_pagamento, ', ', NEW.data_pagamento, ')')
            END,
            USER());
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- G4. Auditoria dos movimentos de stock (RC17): entradas e saídas.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_medicamento_auditoria
AFTER UPDATE ON Medicamentos FOR EACH ROW
BEGIN
  IF NEW.stock <> OLD.stock THEN
    INSERT INTO Auditorias (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Medicamentos', NEW.id_medicamento, 'stock',
            CONCAT(IF(NEW.stock > OLD.stock, 'Entrada de ', 'Saída de '),
                   ABS(NEW.stock - OLD.stock), ' unidade(s): stock de ',
                   OLD.stock, ' para ', NEW.stock),
            USER());
  END IF;
END $$




CREATE PROCEDURE sp_validar_horario (
  IN p_id_consulta INT, IN p_id_veterinario INT, IN p_id_animal INT,
  IN p_data DATE, IN p_hora TIME)
BEGIN
  DECLARE v_id INT;
  DECLARE v_conflitos INT;

  SELECT v.id_funcionario INTO v_id
    FROM Veterinarios AS v
   WHERE v.id_funcionario = p_id_veterinario
     FOR UPDATE;

  -- Verificar se o agendamento pretendido é válido
  IF NOT fn_agendamento_valido(p_id_animal, p_id_veterinario, p_data, p_hora, p_id_consulta) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O agendamento não é válido.';
  END IF;

END $$

DELIMITER ;

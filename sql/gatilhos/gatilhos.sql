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
  IF NOT EXISTS (SELECT 1 FROM Funcionario
                  WHERE id_funcionario = p_id_funcionario
                    AND funcao = 'rececionista') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A consulta tem de ser marcada por um rececionista.';
  END IF;
END $$

-- RC10: o veterinário e o animal têm de estar livres nesse dia e hora. As
-- consultas canceladas não ocupam o horário.
-- Se dois rececionistas marcarem ao mesmo tempo para o mesmo veterinário, o
-- segundo espera pelo primeiro (FOR UPDATE no veterinário) e já vê a consulta
-- dele (FOR SHARE lê os dados mais recentes, e não os do início da transação).
CREATE PROCEDURE sp_validar_horario (
  IN p_id_consulta INT, IN p_id_veterinario INT, IN p_id_animal INT,
  IN p_data DATE, IN p_hora TIME)
BEGIN
  DECLARE v_id INT;
  DECLARE v_conflitos INT;

  SELECT id_funcionario INTO v_id
    FROM Veterinario
   WHERE id_funcionario = p_id_veterinario
     FOR UPDATE;

  SELECT COUNT(*) INTO v_conflitos
    FROM Consulta
   WHERE id_veterinario = p_id_veterinario AND data = p_data AND hora = p_hora
     AND estado <> 'cancelada' AND id_consulta <> p_id_consulta
     FOR SHARE;
  IF v_conflitos > 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O veterinário já tem uma consulta nesse dia e hora.';
  END IF;

  SELECT COUNT(*) INTO v_conflitos
    FROM Consulta
   WHERE id_animal = p_id_animal AND data = p_data AND hora = p_hora
     AND estado <> 'cancelada' AND id_consulta <> p_id_consulta
     FOR SHARE;
  IF v_conflitos > 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O animal já tem uma consulta nesse dia e hora.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- G1. Marcar uma consulta (RD11, RC10, RC14).
-- O preço é copiado da especialidade do veterinário, mesmo que o INSERT traga
-- outro valor. A consulta entra sempre como 'agendada', para que o cancelamento
-- e o pagamento sejam alterações e fiquem na auditoria (G3).
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_inserir
BEFORE INSERT ON Consulta FOR EACH ROW
BEGIN
  DECLARE v_preco DECIMAL(8,2);

  IF NEW.estado <> 'agendada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta nova tem de entrar no estado agendada.';
  END IF;

  CALL sp_validar_rececionista(NEW.id_rececionista);
  CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                          NEW.data, NEW.hora);

  SELECT e.preco INTO v_preco
    FROM Veterinario v
    JOIN Especialidade e ON e.id_especialidade = v.id_especialidade
   WHERE v.id_funcionario = NEW.id_veterinario;
  IF v_preco IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
  END IF;
  SET NEW.preco = v_preco;
END $$

-- -----------------------------------------------------------------------------
-- G2. Alterar uma consulta: as mesmas regras, só quando muda o que elas validam.
-- O preço fica fixo desde a marcação. Só muda se a consulta passar para outro
-- veterinário, e nesse caso é o da especialidade do novo.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_alterar
BEFORE UPDATE ON Consulta FOR EACH ROW
BEGIN
  DECLARE v_preco DECIMAL(8,2);

  IF NEW.id_rececionista <> OLD.id_rececionista THEN
    CALL sp_validar_rececionista(NEW.id_rececionista);
  END IF;

  IF NEW.estado <> 'cancelada'
     AND (OLD.estado = 'cancelada'
          OR NEW.data <> OLD.data OR NEW.hora <> OLD.hora
          OR NEW.id_veterinario <> OLD.id_veterinario
          OR NEW.id_animal <> OLD.id_animal) THEN
    CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                            NEW.data, NEW.hora);
  END IF;

  IF NEW.id_veterinario <> OLD.id_veterinario THEN
    IF OLD.estado <> 'agendada' THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Só se pode mudar o veterinário de uma consulta agendada.';
    END IF;
    SELECT e.preco INTO v_preco
      FROM Veterinario v
      JOIN Especialidade e ON e.id_especialidade = v.id_especialidade
     WHERE v.id_funcionario = NEW.id_veterinario;
    IF v_preco IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
    END IF;
    SET NEW.preco = v_preco;
  ELSEIF NEW.preco <> OLD.preco THEN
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
AFTER UPDATE ON Consulta FOR EACH ROW
BEGIN
  IF NEW.estado = 'cancelada' AND OLD.estado <> 'cancelada' THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'cancelamento',
            LEFT(@motivo_cancelamento, 255), USER());
    SET @motivo_cancelamento = NULL;
  END IF;

  IF NOT (NEW.valor_pago       <=> OLD.valor_pago
      AND NEW.data_pagamento   <=> OLD.data_pagamento
      AND NEW.metodo_pagamento <=> OLD.metodo_pagamento) THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'pagamento',
            CASE
              WHEN OLD.valor_pago IS NULL THEN
                CONCAT('Pagamento de ', NEW.valor_pago, ' (', NEW.metodo_pagamento, ')')
              WHEN NEW.valor_pago IS NULL THEN
                CONCAT('Pagamento anulado: ', OLD.valor_pago, ' (', OLD.metodo_pagamento, ')')
              ELSE
                CONCAT('Pagamento alterado: ',
                       OLD.valor_pago, ' (', OLD.metodo_pagamento, ', ', OLD.data_pagamento, ') para ',
                       NEW.valor_pago, ' (', NEW.metodo_pagamento, ', ', NEW.data_pagamento, ')')
            END,
            USER());
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- G4. Auditoria dos movimentos de stock (RC17): entradas e saídas.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_medicamento_auditoria
AFTER UPDATE ON Medicamento FOR EACH ROW
BEGIN
  IF NEW.stock <> OLD.stock THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Medicamento', NEW.id_medicamento, 'stock',
            CONCAT(IF(NEW.stock > OLD.stock, 'Entrada de ', 'Saída de '),
                   ABS(NEW.stock - OLD.stock), ' unidade(s): stock de ',
                   OLD.stock, ' para ', NEW.stock),
            USER());
  END IF;
END $$

DELIMITER ;

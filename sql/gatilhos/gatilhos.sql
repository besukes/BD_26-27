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
DROP TRIGGER   IF EXISTS tg_consulta_antes_delete;
DROP TRIGGER   IF EXISTS tg_auditoria_antes_delete;
DROP TRIGGER   IF EXISTS tg_consulta_antes_insert;
DROP TRIGGER   IF EXISTS tg_receita_antes_insert;
DROP TRIGGER   IF EXISTS tg_prescricao_antes_insert;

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
  DECLARE v_estado_animal VARCHAR(20);

  IF (NEW.estado <> 'agendada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta nova tem de entrar no estado agendada.';
  END IF;

  CALL sp_validar_rececionista(NEW.id_rececionista);
  CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                          NEW.dia_consulta, NEW.hora_inicio);

  -- Verifica se o veterinário existe
  SELECT e.preco INTO v_preco
    FROM Veterinarios AS v
    JOIN Especialidades AS e
      ON e.id_especialidade = v.id_especialidade
   WHERE v.id_funcionario = NEW.id_veterinario;
  IF v_preco IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
  END IF;

  -- Verifica se o animal está ativo (só se podem agendar consultas novas para animais ativos)
  SELECT a.estado INTO v_estado_animal
    FROM Animais AS a
   WHERE a.id_animal = NEW.id_animal;
  IF (v_estado_animal = 'inativo') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode marcar consultas para animais ativos.';
  END IF;

  SET NEW.preco_consulta = v_preco;
END $$



-- -----------------------------------------------------------------------------
-- G2. Alterar uma consulta: as mesmas regras, só quando muda o que elas validam.
-- O preço fica fixo desde a marcação. 
-- O preço dos medicamentos da receita não entram aqui: 
--    o total é calculado pela vista vw_valor_consulta.
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_alterar
BEFORE UPDATE ON Consultas FOR EACH ROW
BEGIN
  DECLARE v_preco DECIMAL(8,2);

  IF NEW.id_rececionista <> OLD.id_rececionista THEN
    CALL sp_validar_rececionista(NEW.id_rececionista);
  END IF;

  -- Não podemos alterar o veterinário de uma consulta que não esteja agendada.
  -- (ou seja já esteja paga , realizada ou tiver sido cancelada)
  IF (NEW.id_veterinario <> OLD.id_veterinario AND OLD.estado <> 'agendada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode mudar o veterinário de uma consulta agendada.';
  END IF;

  -- Verificamos se o novo estado da consulta é válido tendo em conta o anterior.
  IF(NEW.estado = 'paga' AND (OLD.estado NOT IN ('realizada', 'paga'))) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A alteração de estado que está a ser feita é inválida.';
  ELSEIF (OLD.estado = 'paga' AND NEW.estado <> 'paga') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Não se pode alterar uma consulta paga para outro estado.';
  END IF;

  -- Se o novo estado da consulta não for cancelada, e se ela não tivesse já sido cancelada antes, 
  -- verificamos se mudou o dia, hora, veterinário ou animal.
  -- Se tiver mudado , temos de validar este novo agendamento.
  IF (NEW.estado <> 'cancelada'
     AND (OLD.estado = 'cancelada'
          OR NEW.dia_consulta <> OLD.dia_consulta 
          OR NEW.hora_inicio <> OLD.hora_inicio
          OR NEW.id_veterinario <> OLD.id_veterinario
          OR NEW.id_animal <> OLD.id_animal) 
  )THEN
    CALL sp_validar_horario(NEW.id_consulta, NEW.id_veterinario, NEW.id_animal,
                            NEW.dia_consulta, NEW.hora_inicio);
  END IF;

  -- Se mudou o veterinário temos de garantir que o veterinário existe e ver se não mudou a especialidade da consulta.
  -- Porque o preço da consulta não pode ser alterado
  IF(NEW.id_veterinario <> OLD.id_veterinario) THEN
    SELECT e.preco INTO v_preco
      FROM Veterinarios AS v
      JOIN Especialidades AS e
        ON e.id_especialidade = v.id_especialidade
     WHERE v.id_funcionario = NEW.id_veterinario;
    IF v_preco IS NULL THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O veterinário indicado não existe.';
    END IF;
    SET NEW.preco_consulta = v_preco;
  ELSEIF (NEW.preco_consulta <> OLD.preco_consulta) THEN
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


-- -----------------------------------------------------------------------------
-- G5. Uma consulta não pode ser apagada (RC16).
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_consulta_antes_delete
BEFORE DELETE ON Consultas FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Não é permitido apagar consultas. Só se pode cancelar.';
END $$


-- -----------------------------------------------------------------------------
-- G6. Uma Auditoria não pode ser apagada (RC16).
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_auditoria_antes_delete
BEFORE DELETE ON Auditorias FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Não é permitido apagar registos de auditoria.';
END $$



-- -----------------------------------------------------------------------------
-- G7. Só se pode passar receitas em consultas realizadas (RC11).
-- -----------------------------------------------------------------------------
CREATE TRIGGER tg_receita_antes_insert
BEFORE INSERT ON Receitas FOR EACH ROW
BEGIN
  DECLARE v_estado_consulta VARCHAR(20);
  SELECT c.estado INTO v_estado_consulta
    FROM Consultas AS c
   WHERE c.id_consulta = NEW.id_consulta;

  IF (v_estado_consulta <> 'realizada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode passar receitas em consultas realizadas.';
  END IF;
END $$


-- -------------------------------------------------------------------------------------
-- G8. Impede inserir prescrições em consultas que não estejam sob estado 'realizada' 
-- (RC11 e RC15).
-- -------------------------------------------------------------------------------------
CREATE TRIGGER tg_prescricao_antes_insert
BEFORE INSERT ON Prescricoes FOR EACH ROW
BEGIN
  DECLARE v_estado_consulta VARCHAR(20);

  -- Vamos buscar o estado da consulta associada à receita da prescrição que se está a tentar inserir.
  SELECT c.estado INTO v_estado_consulta
    FROM Receitas AS r
    INNER JOIN Consultas AS c
      ON c.id_consulta = r.id_consulta
   WHERE r.id_receita = NEW.id_receita;

  -- Só podemos adicionar prescricoes associadas a receitas de consultas realizadas.
   IF(v_estado_consulta <> 'realizada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode prescrever medicamentos em consultas realizadas.';
   END IF;
END $$




-- -----------------------------------------------------------------------------
-- Procedimento auxiliar para validar se um agendamento é válido.
-- -----------------------------------------------------------------------------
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

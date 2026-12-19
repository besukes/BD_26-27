-- =============================================================================
-- VetCare — 5.8 Procedimentos, funções e gatilhos
-- SGBD: MySQL 8.0
--
-- Divisão do trabalho entre os três tipos de objetos:
--   * Funções   — cálculos reutilizados pelas vistas, procedimentos e gatilhos
--                 (valor de uma consulta, horário livre, dívida de um cliente).
--   * Gatilhos  — regras que têm de valer sempre, seja qual for a forma como
--                 os dados são alterados (RC10, RC11, RC12, RC14–RC17).
--   * Procedimentos — as operações do dia-a-dia dos requisitos de manipulação
--                 (RM02, RM05, RM06, RM09, RM10, RC16), com as validações e as
--                 mensagens de erro de cada uma. Na 5.2 cada perfil deve
--                 receber EXECUTE só nos procedimentos que lhe dizem respeito.
--
-- Os erros de regras de negócio são lançados com SIGNAL SQLSTATE '45000' e uma
-- mensagem em português, que a aplicação mostra ao utilizador.
--
-- O utilizador gravado na auditoria é USER() (a conta que se ligou), e não
-- CURRENT_USER(), que dentro de um gatilho ou procedimento devolve o DEFINER.
--
-- Os gatilhos são criados depois do povoamento, por isso as consultas e
-- receitas históricas não são verificadas nem mexem no stock.
-- Autor(es):
-- =============================================================================

USE VetCare;

DROP FUNCTION  IF EXISTS fn_valor_consulta;
DROP FUNCTION  IF EXISTS fn_horario_livre;
DROP FUNCTION  IF EXISTS fn_divida_cliente;
DROP PROCEDURE IF EXISTS sp_agendar_consulta;
DROP PROCEDURE IF EXISTS sp_reagendar_consulta;
DROP PROCEDURE IF EXISTS sp_cancelar_consulta;
DROP PROCEDURE IF EXISTS sp_registar_resultado;
DROP PROCEDURE IF EXISTS sp_passar_receita;
DROP PROCEDURE IF EXISTS sp_registar_pagamento;
DROP PROCEDURE IF EXISTS sp_entrada_stock;
DROP PROCEDURE IF EXISTS sp_inativar_animal;
DROP TRIGGER   IF EXISTS trg_consulta_bi;
DROP TRIGGER   IF EXISTS trg_consulta_bu;
DROP TRIGGER   IF EXISTS trg_consulta_au;
DROP TRIGGER   IF EXISTS trg_consulta_bd;
DROP TRIGGER   IF EXISTS trg_animal_bd;
DROP TRIGGER   IF EXISTS trg_receita_bi;
DROP TRIGGER   IF EXISTS trg_receita_ai;
DROP TRIGGER   IF EXISTS trg_receita_bu;
DROP TRIGGER   IF EXISTS trg_receita_bd;
DROP TRIGGER   IF EXISTS trg_medicamento_au;
DROP TRIGGER   IF EXISTS trg_auditoria_bu;
DROP TRIGGER   IF EXISTS trg_auditoria_bd;

DELIMITER $$

-- =============================================================================
-- FUNÇÕES
-- =============================================================================

-- -----------------------------------------------------------------------------
-- F1. fn_valor_consulta(consulta)                            (RM11, RC14)
-- Preço da especialidade do veterinário + soma de quantidade x preço unitário
-- dos medicamentos receitados. Devolve NULL se a consulta não existir.
-- É a mesma regra da vista vw_valor_consulta, mas para uma só consulta, e é
-- usada pelo procedimento e pelo gatilho do pagamento.
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_valor_consulta(p_id_consulta INT)
RETURNS DECIMAL(8,2)
READS SQL DATA
BEGIN
  DECLARE v_preco DECIMAL(8,2);
  DECLARE v_medicamentos DECIMAL(8,2);

  SELECT e.preco INTO v_preco
    FROM Consulta co
    JOIN Veterinario v   ON v.id_funcionario   = co.id_veterinario
    JOIN Especialidade e ON e.id_especialidade = v.id_especialidade
   WHERE co.id_consulta = p_id_consulta;

  IF v_preco IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT COALESCE(SUM(r.quantidade * r.preco_unitario), 0) INTO v_medicamentos
    FROM Receita r
   WHERE r.id_consulta = p_id_consulta;

  RETURN v_preco + v_medicamentos;
END$$

-- -----------------------------------------------------------------------------
-- F2. fn_horario_livre(veterinário, animal, data, hora, consulta a ignorar)
--                                                             (RC10, RM02)
-- TRUE se nem o veterinário nem o animal têm outra consulta (não cancelada)
-- nesse dia e hora. O último parâmetro é a própria consulta quando se está a
-- reagendar (para não colidir consigo mesma); NULL ao agendar.
-- Usa o índice idx_consulta_vet_data_hora e idx_consulta_animal_data_hora.
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_horario_livre(p_id_veterinario INT, p_id_animal INT,
                                 p_data DATE, p_hora TIME, p_ignorar INT)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
  RETURN NOT EXISTS (
           SELECT 1 FROM Consulta
            WHERE id_veterinario = p_id_veterinario
              AND data = p_data AND hora = p_hora
              AND estado <> 'cancelada'
              AND id_consulta <> COALESCE(p_ignorar, 0))
     AND NOT EXISTS (
           SELECT 1 FROM Consulta
            WHERE id_animal = p_id_animal
              AND data = p_data AND hora = p_hora
              AND estado <> 'cancelada'
              AND id_consulta <> COALESCE(p_ignorar, 0));
END$$

-- -----------------------------------------------------------------------------
-- F3. fn_divida_cliente(cliente)                             (RM12)
-- Total que um cliente deve: soma do valor das consultas realizadas (e ainda
-- não pagas) de todos os seus animais. 0 se não dever nada.
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_divida_cliente(p_id_cliente INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(10,2);

  SELECT COALESCE(SUM(fn_valor_consulta(co.id_consulta)), 0) INTO v_total
    FROM Consulta co
    JOIN Animal a ON a.id_animal = co.id_animal
   WHERE a.id_cliente = p_id_cliente
     AND co.estado = 'realizada';

  RETURN v_total;
END$$


-- =============================================================================
-- GATILHOS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- G1. trg_consulta_bi — antes de inserir uma consulta      (RC10, RC16, RD11)
--   * uma consulta nova começa sempre no estado 'agendada';
--   * o animal tem de estar ativo (um animal inativo já não vem à clínica);
--   * quem marca tem de ser um rececionista (a FK só garante que é funcionário);
--   * o veterinário e o animal têm de estar livres nesse dia e hora (RC10).
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_consulta_bi
BEFORE INSERT ON Consulta
FOR EACH ROW
BEGIN
  IF NEW.estado <> 'agendada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta nova tem de ficar no estado agendada.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM Animal
                  WHERE id_animal = NEW.id_animal AND estado = 'ativo') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O animal não existe ou está inativo.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM Funcionario
                  WHERE id_funcionario = NEW.id_rececionista
                    AND funcao = 'rececionista') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A consulta tem de ser marcada por um rececionista.';
  END IF;

  IF NOT fn_horario_livre(NEW.id_veterinario, NEW.id_animal,
                          NEW.data, NEW.hora, NULL) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O veterinário ou o animal já têm uma consulta nesse dia e hora.';
  END IF;
END$$

-- -----------------------------------------------------------------------------
-- G2. trg_consulta_bu — antes de alterar uma consulta      (RC10, RC14, RC15)
-- Ciclo de vida da consulta:
--
--     agendada ──► realizada ──► paga
--        │
--        └──────► cancelada
--
--   * só são aceites as passagens do diagrama; 'paga' e 'cancelada' são finais;
--   * data, hora, animal e veterinário só mudam enquanto está agendada, e o
--     novo horário tem de estar livre (RC10);
--   * uma consulta cancelada não pode ser alterada;
--   * numa consulta paga só se podem corrigir a data e o método do pagamento;
--   * o valor pago é sempre o calculado por fn_valor_consulta (RC14): o que
--     vier no UPDATE é substituído.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_consulta_bu
BEFORE UPDATE ON Consulta
FOR EACH ROW
BEGIN
  IF OLD.estado <> NEW.estado
     AND NOT ((OLD.estado = 'agendada'  AND NEW.estado IN ('realizada', 'cancelada'))
           OR (OLD.estado = 'realizada' AND NEW.estado = 'paga')) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Mudança de estado da consulta não permitida.';
  END IF;

  IF OLD.estado = 'cancelada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta cancelada não pode ser alterada.';
  END IF;

  IF (NEW.data <> OLD.data OR NEW.hora <> OLD.hora
      OR NEW.id_animal <> OLD.id_animal OR NEW.id_veterinario <> OLD.id_veterinario) THEN
    IF OLD.estado <> 'agendada' THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Só uma consulta agendada pode mudar de data, hora, animal ou veterinário.';
    END IF;
    IF NOT fn_horario_livre(NEW.id_veterinario, NEW.id_animal,
                            NEW.data, NEW.hora, OLD.id_consulta) THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'O veterinário ou o animal já têm uma consulta nesse dia e hora.';
    END IF;
  END IF;

  IF OLD.estado = 'paga'
     AND (NOT (NEW.peso <=> OLD.peso) OR NOT (NEW.relatorio <=> OLD.relatorio)
          OR NEW.motivo <> OLD.motivo) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Uma consulta paga já não pode ser alterada (só o pagamento).';
  END IF;

  IF NEW.estado = 'paga' THEN
    SET NEW.valor_pago = fn_valor_consulta(OLD.id_consulta);
  END IF;
END$$

-- -----------------------------------------------------------------------------
-- G3. trg_consulta_au — depois de alterar uma consulta     (RC17, RM20)
-- Regista na auditoria os cancelamentos, os pagamentos e as alterações a um
-- pagamento, e também os reagendamentos.
-- O motivo do cancelamento chega pela variável de sessão
-- @vc_motivo_cancelamento, que o procedimento sp_cancelar_consulta preenche.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_consulta_au
AFTER UPDATE ON Consulta
FOR EACH ROW
BEGIN
  IF OLD.estado <> 'cancelada' AND NEW.estado = 'cancelada' THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'cancelamento',
            COALESCE(@vc_motivo_cancelamento, 'Cancelada sem motivo indicado'), USER());

  ELSEIF OLD.estado <> 'paga' AND NEW.estado = 'paga' THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'pagamento',
            CONCAT('Pagamento de ', NEW.valor_pago, ' (', NEW.metodo_pagamento, ')'), USER());

  ELSEIF OLD.estado = 'paga'
         AND (NOT (NEW.valor_pago <=> OLD.valor_pago)
              OR NOT (NEW.data_pagamento <=> OLD.data_pagamento)
              OR NOT (NEW.metodo_pagamento <=> OLD.metodo_pagamento)) THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'alteracao pagamento',
            CONCAT('De ', OLD.valor_pago, ' ', OLD.data_pagamento, ' ', OLD.metodo_pagamento,
                   ' para ', NEW.valor_pago, ' ', NEW.data_pagamento, ' ', NEW.metodo_pagamento),
            USER());
  END IF;

  IF NEW.data <> OLD.data OR NEW.hora <> OLD.hora THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Consulta', NEW.id_consulta, 'reagendamento',
            CONCAT('De ', OLD.data, ' ', TIME_FORMAT(OLD.hora, '%H:%i'),
                   ' para ', NEW.data, ' ', TIME_FORMAT(NEW.hora, '%H:%i')),
            USER());
  END IF;
END$$

-- -----------------------------------------------------------------------------
-- G4/G5. Nenhum registo é apagado                            (RC15, RC16)
-- Consultas e animais não se apagam: cancelam-se ou ficam inativos.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_consulta_bd
BEFORE DELETE ON Consulta
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'As consultas não se apagam: cancele a consulta.';
END$$

CREATE TRIGGER trg_animal_bd
BEFORE DELETE ON Animal
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Os animais não se apagam: passe o animal a inativo.';
END$$

-- -----------------------------------------------------------------------------
-- G6. trg_receita_bi — antes de inserir uma linha de receita   (RC11, RC12)
--   * só se receita numa consulta realizada (depois de paga, o valor já foi
--     cobrado e não pode mudar);
--   * o medicamento tem de ter stock suficiente. A linha do medicamento fica
--     bloqueada (FOR UPDATE) até ao fim da transação, para que duas receitas
--     ao mesmo tempo não gastem as mesmas unidades;
--   * se o preço unitário não vier preenchido, fica o preço atual (RD14).
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_receita_bi
BEFORE INSERT ON Receita
FOR EACH ROW
BEGIN
  DECLARE v_stock INT;
  DECLARE v_preco DECIMAL(8,2);
  DECLARE v_msg   VARCHAR(255);

  IF NOT EXISTS (SELECT 1 FROM Consulta
                  WHERE id_consulta = NEW.id_consulta AND estado = 'realizada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode passar receita numa consulta realizada.';
  END IF;

  SELECT stock, preco_atual INTO v_stock, v_preco
    FROM Medicamento
   WHERE id_medicamento = NEW.id_medicamento
     FOR UPDATE;

  IF v_stock IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Medicamento inexistente.';
  END IF;

  IF v_stock < NEW.quantidade THEN
    SET v_msg = CONCAT('Stock insuficiente do medicamento ', NEW.id_medicamento,
                       ': pedidas ', NEW.quantidade, ', disponíveis ', v_stock, '.');
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;

  IF NEW.preco_unitario IS NULL THEN
    SET NEW.preco_unitario = v_preco;
  END IF;
END$$

-- -----------------------------------------------------------------------------
-- G7. trg_receita_ai — depois de inserir uma linha de receita   (RC12, RC13)
-- Baixa o stock na quantidade fornecida. Como corre dentro da mesma instrução
-- que o INSERT, se a atualização falhar o INSERT também é desfeito.
-- A variável @vc_origem_stock diz ao gatilho do medicamento de onde veio a
-- saída, para a auditoria.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_receita_ai
AFTER INSERT ON Receita
FOR EACH ROW
BEGIN
  SET @vc_origem_stock = CONCAT('receita da consulta ', NEW.id_consulta);
  UPDATE Medicamento
     SET stock = stock - NEW.quantidade
   WHERE id_medicamento = NEW.id_medicamento;
  SET @vc_origem_stock = NULL;
END$$

-- -----------------------------------------------------------------------------
-- G8/G9. Uma receita passada não se altera nem se apaga      (RC12, RC16)
-- Alterar a quantidade deixaria o stock errado; apagar perderia o histórico.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_receita_bu
BEFORE UPDATE ON Receita
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Uma receita passada não pode ser alterada.';
END$$

CREATE TRIGGER trg_receita_bd
BEFORE DELETE ON Receita
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Uma receita passada não pode ser apagada.';
END$$

-- -----------------------------------------------------------------------------
-- G10. trg_medicamento_au — depois de alterar um medicamento   (RC17)
-- Cada mudança de stock (entrada em armazém ou saída por receita) e cada
-- mudança de preço fica na auditoria, com o valor antes e depois.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_medicamento_au
AFTER UPDATE ON Medicamento
FOR EACH ROW
BEGIN
  IF NEW.stock <> OLD.stock THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Medicamento', NEW.id_medicamento, 'stock',
            CONCAT(IF(NEW.stock > OLD.stock, 'Entrada de ', 'Saída de '),
                   ABS(NEW.stock - OLD.stock), ' unidade(s)',
                   COALESCE(CONCAT(' (', @vc_origem_stock, ')'), ''),
                   ': ', OLD.stock, ' -> ', NEW.stock),
            USER());
  END IF;

  IF NEW.preco_atual <> OLD.preco_atual THEN
    INSERT INTO Auditoria (tabela, id_registo, operacao, detalhe, utilizador)
    VALUES ('Medicamento', NEW.id_medicamento, 'preco',
            CONCAT('Preço ', OLD.preco_atual, ' -> ', NEW.preco_atual), USER());
  END IF;
END$$

-- -----------------------------------------------------------------------------
-- G11/G12. A auditoria só cresce                              (RC17)
-- Um registo de auditoria que se pudesse alterar ou apagar não servia de prova.
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_auditoria_bu
BEFORE UPDATE ON Auditoria
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'O registo de auditoria não pode ser alterado.';
END$$

CREATE TRIGGER trg_auditoria_bd
BEFORE DELETE ON Auditoria
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'O registo de auditoria não pode ser apagado.';
END$$


-- =============================================================================
-- PROCEDIMENTOS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- P1. sp_agendar_consulta                                     (RM02, RC10)
-- Rececionista. Marca uma consulta para o futuro e devolve o seu número.
-- O gatilho trg_consulta_bi volta a verificar o horário, o animal e o
-- rececionista; aqui verifica-se antes para dar uma mensagem clara e para
-- não aceitar marcações no passado.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_agendar_consulta(
  IN  p_id_animal       INT,
  IN  p_id_veterinario  INT,
  IN  p_id_rececionista INT,
  IN  p_data            DATE,
  IN  p_hora            TIME,
  IN  p_motivo          VARCHAR(100),
  OUT p_id_consulta     INT)
BEGIN
  IF TIMESTAMP(p_data, p_hora) <= NOW() THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Não se podem marcar consultas no passado.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM Veterinario WHERE id_funcionario = p_id_veterinario) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Veterinário inexistente.';
  END IF;

  IF NOT fn_horario_livre(p_id_veterinario, p_id_animal, p_data, p_hora, NULL) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O veterinário ou o animal já têm uma consulta nesse dia e hora.';
  END IF;

  INSERT INTO Consulta (data, hora, motivo, id_animal, id_veterinario,
                        id_rececionista, data_marcacao)
  VALUES (p_data, p_hora, p_motivo, p_id_animal, p_id_veterinario,
          p_id_rececionista, CURDATE());

  SET p_id_consulta = LAST_INSERT_ID();
END$$

-- -----------------------------------------------------------------------------
-- P2. sp_reagendar_consulta                                   (RM02, RC10)
-- Rececionista. Muda o dia e a hora de uma consulta agendada. O gatilho
-- trg_consulta_bu verifica o novo horário e trg_consulta_au regista a mudança.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_reagendar_consulta(
  IN p_id_consulta INT,
  IN p_data        DATE,
  IN p_hora        TIME)
BEGIN
  IF TIMESTAMP(p_data, p_hora) <= NOW() THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Não se podem marcar consultas no passado.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM Consulta
                  WHERE id_consulta = p_id_consulta AND estado = 'agendada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode reagendar uma consulta agendada.';
  END IF;

  UPDATE Consulta
     SET data = p_data, hora = p_hora
   WHERE id_consulta = p_id_consulta;
END$$

-- -----------------------------------------------------------------------------
-- P3. sp_cancelar_consulta                                    (RM02, RC16, RC17)
-- Rececionista. A consulta não é apagada: passa a 'cancelada'. O motivo vai
-- para a auditoria através do gatilho trg_consulta_au.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_cancelar_consulta(
  IN p_id_consulta INT,
  IN p_motivo      VARCHAR(200))
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Consulta
                  WHERE id_consulta = p_id_consulta AND estado = 'agendada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode cancelar uma consulta agendada.';
  END IF;

  SET @vc_motivo_cancelamento = p_motivo;
  UPDATE Consulta SET estado = 'cancelada' WHERE id_consulta = p_id_consulta;
  SET @vc_motivo_cancelamento = NULL;
END$$

-- -----------------------------------------------------------------------------
-- P4. sp_registar_resultado                                   (RM05)
-- Veterinário. Regista o peso e o relatório; a consulta passa a 'realizada'.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_registar_resultado(
  IN p_id_consulta INT,
  IN p_peso        DECIMAL(6,2),
  IN p_relatorio   TEXT)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Consulta
                  WHERE id_consulta = p_id_consulta AND estado = 'agendada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se regista o resultado de uma consulta agendada.';
  END IF;

  IF p_peso IS NULL OR p_peso <= 0
     OR p_relatorio IS NULL OR TRIM(p_relatorio) = '' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O peso e o relatório são obrigatórios.';
  END IF;

  UPDATE Consulta
     SET peso = p_peso, relatorio = p_relatorio, estado = 'realizada'
   WHERE id_consulta = p_id_consulta;
END$$

-- -----------------------------------------------------------------------------
-- P5. sp_passar_receita — EXEMPLO DE TRANSAÇÃO        (RM06, RC11, RC12, RC13)
-- Veterinário. Passa a receita de uma consulta realizada. Os medicamentos
-- chegam numa lista JSON, um objeto por medicamento:
--   '[{"medicamento": 6, "quantidade": 10, "dose": "1 comprimido",
--      "frequencia": "de 24 em 24 h", "duracao": 10}, ...]'
--
-- Cada linha é inserida à vez; por cada uma, o gatilho trg_receita_bi
-- confirma o stock e trg_receita_ai baixa-o. Se faltar stock num medicamento
-- (ou houver outro erro qualquer), o handler faz ROLLBACK e as linhas já
-- inseridas e o stock já baixado nos medicamentos anteriores são desfeitos:
-- ou fica a receita inteira com o stock atualizado, ou não fica nada (RC13).
--
-- A consulta é lida com FOR UPDATE: se dois pedidos tentarem passar receita na
-- mesma consulta ao mesmo tempo, o segundo espera e depois encontra a receita
-- já passada (no máximo uma receita por consulta, RC11).
--
-- Nota: START TRANSACTION confirma (COMMIT) uma transação que já estivesse
-- aberta na sessão; o procedimento deve ser chamado fora de transações.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_passar_receita(
  IN p_id_consulta  INT,
  IN p_medicamentos JSON)
BEGIN
  DECLARE v_n      INT;
  DECLARE v_i      INT DEFAULT 0;
  DECLARE v_estado VARCHAR(10);
  DECLARE v_item   JSON;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;              -- devolve o erro original a quem chamou
  END;

  IF p_medicamentos IS NULL OR JSON_TYPE(p_medicamentos) <> 'ARRAY'
     OR JSON_LENGTH(p_medicamentos) = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A receita tem de ter pelo menos um medicamento.';
  END IF;
  SET v_n = JSON_LENGTH(p_medicamentos);

  START TRANSACTION;

  SELECT estado INTO v_estado
    FROM Consulta
   WHERE id_consulta = p_id_consulta
     FOR UPDATE;

  IF v_estado IS NULL OR v_estado <> 'realizada' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode passar receita numa consulta realizada.';
  END IF;

  IF EXISTS (SELECT 1 FROM Receita WHERE id_consulta = p_id_consulta) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Esta consulta já tem receita (no máximo uma por consulta).';
  END IF;

  WHILE v_i < v_n DO
    SET v_item = JSON_EXTRACT(p_medicamentos, CONCAT('$[', v_i, ']'));

    INSERT INTO Receita (id_consulta, id_medicamento, quantidade, dose,
                         frequencia, duracao_dias, preco_unitario)
    VALUES (p_id_consulta,
            JSON_EXTRACT(v_item, '$.medicamento'),
            JSON_EXTRACT(v_item, '$.quantidade'),
            JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.dose')),
            JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.frequencia')),
            JSON_EXTRACT(v_item, '$.duracao'),
            NULL);                     -- o gatilho põe o preço atual

    SET v_i = v_i + 1;
  END WHILE;

  COMMIT;
END$$

-- -----------------------------------------------------------------------------
-- P6. sp_registar_pagamento                                   (RM10, RC14, RC15)
-- Rececionista. Só uma consulta realizada passa a paga; o valor é calculado
-- por fn_valor_consulta (o rececionista não o escreve) e devolvido em
-- p_valor. O gatilho trg_consulta_au regista o pagamento na auditoria.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_registar_pagamento(
  IN  p_id_consulta INT,
  IN  p_metodo      VARCHAR(10),
  OUT p_valor       DECIMAL(8,2))
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Consulta
                  WHERE id_consulta = p_id_consulta AND estado = 'realizada') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só uma consulta realizada (e ainda não paga) pode ser paga.';
  END IF;

  IF p_metodo IS NULL OR p_metodo NOT IN ('numerario', 'multibanco', 'mbway') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Método de pagamento inválido (numerario, multibanco ou mbway).';
  END IF;

  SET p_valor = fn_valor_consulta(p_id_consulta);

  UPDATE Consulta
     SET estado = 'paga',
         valor_pago = p_valor,
         data_pagamento = CURDATE(),
         metodo_pagamento = p_metodo
   WHERE id_consulta = p_id_consulta;
END$$

-- -----------------------------------------------------------------------------
-- P7. sp_entrada_stock                                        (RM09, RC17)
-- Responsável de armazém. Soma unidades ao stock; o gatilho
-- trg_medicamento_au regista a entrada na auditoria.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_entrada_stock(
  IN p_id_medicamento INT,
  IN p_quantidade     INT)
BEGIN
  IF p_quantidade IS NULL OR p_quantidade <= 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A quantidade de uma entrada tem de ser maior do que zero.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM Medicamento WHERE id_medicamento = p_id_medicamento) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Medicamento inexistente.';
  END IF;

  SET @vc_origem_stock = 'entrada em armazém';
  UPDATE Medicamento
     SET stock = stock + p_quantidade
   WHERE id_medicamento = p_id_medicamento;
  SET @vc_origem_stock = NULL;
END$$

-- -----------------------------------------------------------------------------
-- P8. sp_inativar_animal — segundo exemplo de transação       (RM01, RC16)
-- Rececionista. Quando um animal morre ou deixa a clínica, fica inativo (não
-- é apagado) e as consultas que ainda tinha agendadas são canceladas, com o
-- motivo indicado. As duas alterações formam uma transação: não pode ficar um
-- animal inativo com consultas marcadas, nem consultas canceladas de um animal
-- que continua ativo.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_inativar_animal(
  IN  p_id_animal  INT,
  IN  p_motivo     VARCHAR(200),
  OUT p_canceladas INT)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET @vc_motivo_cancelamento = NULL;
    RESIGNAL;
  END;

  START TRANSACTION;

  IF NOT EXISTS (SELECT 1 FROM Animal
                  WHERE id_animal = p_id_animal AND estado = 'ativo'
                    FOR UPDATE) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O animal não existe ou já está inativo.';
  END IF;

  SET @vc_motivo_cancelamento = CONCAT('Animal inativado: ', p_motivo);
  UPDATE Consulta
     SET estado = 'cancelada'
   WHERE id_animal = p_id_animal AND estado = 'agendada';
  SET p_canceladas = ROW_COUNT();
  SET @vc_motivo_cancelamento = NULL;

  UPDATE Animal SET estado = 'inativo' WHERE id_animal = p_id_animal;

  COMMIT;
END$$

DELIMITER ;

-- -----------------------------------------------------------------------------
-- Verificação: objetos criados.
-- -----------------------------------------------------------------------------
SELECT routine_type AS tipo, routine_name AS nome
  FROM information_schema.routines
 WHERE routine_schema = 'VetCare'
 ORDER BY routine_type, routine_name;

SELECT event_object_table AS tabela, trigger_name AS gatilho,
       action_timing AS momento, event_manipulation AS evento
  FROM information_schema.triggers
 WHERE trigger_schema = 'VetCare'
 ORDER BY event_object_table, action_timing, event_manipulation;

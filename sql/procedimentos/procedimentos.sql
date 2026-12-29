-- =============================================================================
-- VetCare — 5.8 Procedimentos e funções
-- Cada procedimento faz uma operação dos requisitos de manipulação (RM). O
-- horário livre, o rececionista, o preço da consulta e a auditoria são tratados
-- pelos gatilhos de sql/gatilhos/gatilhos.sql, que disparam com estas escritas.
-- Correr depois das vistas e dos gatilhos.
-- Autor(es):
-- =============================================================================

USE VetCare;

DROP FUNCTION  IF EXISTS fn_valor_consulta;
DROP FUNCTION  IF EXISTS fn_divida_cliente;
DROP FUNCTION  IF EXISTS fn_get_tempo_consulta;
DROP FUNCTION  IF EXISTS fn_veterinario_livre;
DROP FUNCTION  IF EXISTS fn_animal_livre;
DROP FUNCTION  IF EXISTS fn_data_agendamento_valida;
DROP FUNCTION  IF EXISTS fn_agendamento_valido;
DROP PROCEDURE IF EXISTS sp_registar_cliente;
DROP PROCEDURE IF EXISTS sp_agendar_consulta;
DROP PROCEDURE IF EXISTS sp_reagendar_consulta;
DROP PROCEDURE IF EXISTS sp_cancelar_consulta;
DROP PROCEDURE IF EXISTS sp_registar_resultado;
DROP PROCEDURE IF EXISTS sp_passar_receita;
DROP PROCEDURE IF EXISTS sp_entrada_stock;
DROP PROCEDURE IF EXISTS sp_registar_pagamento;
DROP PROCEDURE IF EXISTS sp_faturacao_periodo;

DELIMITER $$

-- =============================================================================
-- FUNÇÕES
-- =============================================================================

-- -----------------------------------------------------------------------------
-- F1. Valor a pagar por uma consulta                         (RM11, RC14)
-- Preço da consulta + medicamentos receitados. NULL se a consulta não existir
-- ou ainda não tiver sido realizada.
--   SELECT fn_valor_consulta(17);
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_valor_consulta (p_id_consulta INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_valor DECIMAL(10,2);

  SELECT valor_total INTO v_valor
    FROM vw_valor_consulta
   WHERE id_consulta = p_id_consulta;

  RETURN v_valor;
END $$

-- -----------------------------------------------------------------------------
-- F2. Total que um cliente tem por pagar                     (RM12)
--   SELECT nome, fn_divida_cliente(id_cliente) FROM Cliente;
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_divida_cliente (p_id_cliente INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_total DECIMAL(10,2);

  SELECT COALESCE(SUM(valor_em_divida), 0) INTO v_total
    FROM vw_consultas_por_pagar
   WHERE id_cliente = p_id_cliente;

  RETURN v_total;
END $$

-- ------------------------------------------------------------
-- F3 . Função que dado um veterinário devolve o tempo que uma consulta com ele demora
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_get_tempo_consulta (p_id_veterinario INT)
RETURNS TIME
READS SQL DATA
BEGIN
  DECLARE v_vet_especialidade ENUM('clinico geral','dermatologia','ortopedia');
  DECLARE v_tempo_consulta TIME;
  
  SELECT e.designacao INTO v_vet_especialidade
    FROM Veterinarios AS v
    JOIN Especialidades AS e ON 
    v.id_especialidade = e.id_especialidade
   WHERE v.id_veterinario = p_id_veterinario;

  IF(v_vet_especialidade = 'clinico geral') THEN
    SET v_tempo_consulta = '00:20:00';
  ELSEIF(v_vet_especialidade = 'dermatologia') THEN
    SET v_tempo_consulta = '00:30:00';
  ELSEIF(v_vet_especialidade = 'ortopedia') THEN
    SET v_tempo_consulta = '00:40:00';
  END IF;

  RETURN v_tempo_consulta;
END $$


-- -----------------------------------------------------------------------------
-- F4. O veterinário está livre nesse dia e hora?             (RM02, RC10)
-- Devolve 1 (livre) ou 0 (ocupado). Serve para a receção escolher o veterinário
-- antes de marcar; quem impede a marcação repetida é o gatilho.
--   SELECT veterinario FROM vw_veterinarios
--    WHERE fn_veterinario_livre(id_veterinario, '2027-01-05', '10:00');
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_veterinario_livre (p_id_veterinario INT, p_data DATE, p_hora TIME)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
  DECLARE v_tempo_consulta TIME;
  SET v_tempo_consulta = fn_get_tempo_consulta(p_id_veterinario);

  -- O veterinario está livre se não existir nenhuma consulta não cancelada desse mesmo veterinario
  -- tal que a duração da consulta coincida com a hora de inicio da nova consulta. 
  -- Ou seja, se a hora de inicio da nova consulta for maior que a hora de inicio da consulta existente 
  -- + o tempo da consulta, então o veterinario está livre.
  -- Importante denotar que a clinica só está aberta entre as 8h e as 23h
  RETURN NOT EXISTS 
    (SELECT 1 FROM Consultas AS c
      WHERE c.id_veterinario = p_id_veterinario AND c.estado <> 'cancelada'
        AND (c.dia_consulta = p_data 
          AND (
              -- Verifica se a duração da consulta existente coincide com a hora de inicio da nova consulta
              (p_hora >= c.hora_inicio 
                AND p_hora < ADDTIME(c.hora_inicio, v_tempo_consulta)
              ) 
              -- Verifica se a hora de inicio de uma existente consulta coincide com a duração que esta consulta teria
              -- Damos um desconto de 10 minutos , assim podem haver tempos de espera mas haverá mais consultas
              OR 
              (p_hora < c.hora_inicio 
                AND ADDTIME(p_hora, SUBTIME(v_tempo_consulta,'00:10:00')) > c.hora_inicio
              )
          )
        )
    );
END $$



-- -----------------------------------------------------------------------------
-- F5. O animal está livre nesse dia e hora?            
-- Devolve 1 (livre) ou 0 (ocupado).
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_animal_livre (p_id_veterinario INT , p_animal INT, p_data DATE, p_hora TIME)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
  DECLARE v_tempo_consulta TIME DEFAULT fn_get_tempo_consulta(p_id_veterinario);

  -- O animal está livre se não existir nenhuma consulta não cancelada desse mesmo animal
  -- tal que a duração da consulta coincida com a hora de inicio da nova consulta. 
  -- Ou seja, se a hora de inicio da nova consulta for maior que a hora de inicio da consulta existente 
  -- + o tempo da consulta, então o animal está livre.
  -- Importante denotar que a clinica só está aberta entre as 8h e as 23h
  RETURN NOT EXISTS 
    (SELECT 1 FROM Consultas AS c
      WHERE c.id_animal = p_animal AND c.estado <> 'cancelada'
        AND (c.dia_consulta = p_data 
          AND (
              -- Verifica se a duração da consulta existente coincide com a hora de inicio da nova consulta
              (p_hora >= c.hora_inicio 
                AND p_hora < ADDTIME(c.hora_inicio, v_tempo_consulta)
              ) 
              -- Verifica se a hora de inicio de uma existente consulta coincide com a duração que esta consulta teria
              -- Damos um desconto de 10 minutos , assim podem haver tempos de espera mas haverá mais consultas
              OR 
              (p_hora < c.hora_inicio 
                AND ADDTIME(p_hora, SUBTIME(v_tempo_consulta,'00:10:00')) > c.hora_inicio
              )
          )
        )
    );
END $$


-- ---------------------------------------------------------------------
-- F6. Devolve true se a data e hora do agendamento são válidas e false caso contrário
-- Só é possivel agendar uma consulta se a data for maior ou igual a data atual 
-- e a hora estiver entre as 8h e as 22h30min , pois o horário de funcionamento da clinica é das 8h às 23h 
-- e a consulta mais longa é de 40 minutos (ortopedia) , logo a consulta mais tardia que pode ser agendada é às 22h30min. 
-- havendo assim uma folga de 10 minutos possível mas nada preocupante
-- ----------------------------------------------------------------------
CREATE FUNCTION fn_data_agendamento_valida(p_data DATE, p_hora TIME)
RETURNS BOOLEAN
NO SQL
BEGIN
  RETURN (p_data >= CURDATE() AND p_hora >= '08:00:00' AND p_hora <= '22:30:00');
END $$


-- ----------------------------------------------------------------
-- F7. Devolve true se o agendamento é válido e false caso contrário
--    Verifica se o agendamento é válido tendo em conta a data e hora da consulta 
--    e se o veterinário está livre nesse dia e hora
-- ------------------------------------------------------------------
CREATE FUNCTION fn_agendamento_valido(p_id_animal INT, p_id_veterinario INT, p_data DATE, p_hora TIME)
RETURNS BOOLEAN
NO SQL
BEGIN
  -- Verificamos primeiro se a data e hora em que queremos agendar é válida
  IF (NOT fn_data_agendamento_valida(p_data, p_hora)) THEN
    SIGNAL SQLSTATE '45000' 
    SET MESSAGE_TEXT = 'A clínica só funciona entre as 8h e as 23h.Só da para agendar consultas entre as 8h e 22h30min.';
    RETURN FALSE;
  END IF;
  -- Verificamos se o veterinário está livre nesse dia e hora
  IF (NOT fn_veterinario_livre(p_id_veterinario, p_data, p_hora)) THEN
    SIGNAL SQLSTATE '45000' 
    SET MESSAGE_TEXT = 'O veterinário não está livre nesse dia e hora.';
    RETURN FALSE;
  END IF;
  IF(NOT fn_animal_livre(p_id_animal, p_data, p_hora)) THEN
    SIGNAL SQLSTATE '45000' 
    SET MESSAGE_TEXT = 'O animal já possui uma consulta marcada que coincide com o horário deste agendamento.';
    RETURN FALSE;
  END IF;
  RETURN TRUE;
END $$



-- -----------------------------------------------------------------------------
-- F8. Devolve o preço total dos medicamentos receitados numa receita
-- -----------------------------------------------------------------------------
CREATE FUNCTION fn_get_preco_medicamentos (p_id_receita INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_preco_total DECIMAL(10,2);

  SELECT SUM(quantidade * preco_unitario) INTO v_preco_total
    FROM Prescricoes AS p
   WHERE p.id_receita = p_id_receita;

  IF v_preco_total IS NULL THEN
    SET v_preco_total = 0.00;
  END IF;

  RETURN v_preco_total;
END $$




-- =============================================================================
-- PROCEDIMENTOS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- P1. Registar um cliente com o primeiro telefone            (RM01, RD01–RD03)
-- Se o código postal ainda não existir, também é criado. São até três INSERT
-- numa transação: se um falhar, não fica nada gravado.
--   CALL sp_registar_cliente('223344556', 'Rui Barbosa', NULL, 'Rua Nova, 5',
--                            '4700-001', 'Braga', '919998877');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_registar_cliente (
  IN  p_nif         CHAR(9),
  IN  p_nome        VARCHAR(75),
  IN  p_email       VARCHAR(100), -- como o email pode ser null nao sei se ha problema ter isto aqui
  IN  p_rua         VARCHAR(100),
  IN  p_cod_postal  CHAR(8),
  IN  p_localidade  VARCHAR(45),
  IN  p_telefone    VARCHAR(15)
)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;                          -- devolve o erro original a quem chamou
  END;

  START TRANSACTION;

  IF NOT EXISTS (SELECT 1 FROM CodigosPostais WHERE cod_postal = p_cod_postal) THEN
    INSERT INTO CodigosPostais (cod_postal, localidade)
    VALUES (p_cod_postal, p_localidade);
  END IF;

  INSERT INTO Clientes (nif, nome, email, rua, cod_postal)
  VALUES (p_nif, p_nome, p_email, p_rua, p_cod_postal);

  INSERT INTO Telefones_Clientes (nif_cliente, telefone)
  VALUES (p_nif, p_telefone);

  COMMIT;
END $$





-- -----------------------------------------------------------------------------
-- P2. Agendar uma consulta                                   (RM02)
-- Os gatilhos validam o horário e o rececionista e preenchem o preço.
--   CALL sp_agendar_consulta(1, 3, 5, '2027-01-05', '10:00', 'Check-up', @id_consulta);
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_agendar_consulta (
  IN  p_id_animal        INT,
  IN  p_id_veterinario   INT,
  IN  p_id_rececionista  INT,
  IN  p_data             DATE,
  IN  p_hora             TIME,
  IN  p_motivo           VARCHAR(100),
  OUT p_id_consulta      INT)
BEGIN
  DECLARE consulta_preco DECIMAL(8,2);
  -- Estes IFS servem para verificar se a consulta a ser agendada é válida
  -- Verificamos se o animal existe , se a data e hora são válidas 
  -- e se o veterinário está livre nesse dia e hora
  IF(NOT EXISTS (SELECT 1 FROM Animais AS a WHERE (a.id_animal = p_id_animal AND a.estado = 'ativo'))) THEN
      SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O animal não existe ou está inativo.';
  ELSEIF (NOT fn_agendamento_valido(p_id_animal,p_id_veterinario, p_data, p_hora)) THEN
      SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O agendamento não é válido.';
  END IF;

  -- Vamos buscar o preço da especialidade , que é o preco base da consulta
  SELECT e.preco 
  INTO consulta_preco
  FROM Veterinarios AS v
  JOIN Especialidades AS e
    ON e.id_especialidade = v.id_especialidade
  WHERE v.id_veterinario = p_id_veterinario;

  -- Inserimos os valores todos na nova consulta
  INSERT INTO Consultas (dia_consulta, hora_inicio , motivo, id_animal, id_veterinario,
                        id_rececionista, data_marcacao,preco_consulta)
  VALUES (p_data, p_hora, p_motivo, p_id_animal, p_id_veterinario,
          p_id_rececionista, CURDATE() , consulta_preco);
  SET p_id_consulta = LAST_INSERT_ID();
END $$



-- -----------------------------------------------------------------------------
-- P3. Reagendar uma consulta                                 (RM02)
-- ROW_COUNT() diz quantas linhas o UPDATE alterou: 0 quer dizer que a consulta
-- não estava no estado certo. P4, P5 e P8 usam a mesma verificação.
--   CALL sp_reagendar_consulta(10,23, '2027-01-06', '11:30');
-- p_data seria a nova data(dia mes e ano) e p_hora a nova hora da consulta.
-- Temos tambem que dar o ID rececionista que reagendou a consulta
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_reagendar_consulta (
  IN p_id_rececionista INT, IN p_id_consulta INT, IN p_data DATE, IN p_hora TIME)
BEGIN
  DECLARE v_id_vet INT;
  DECLARE v_id_animal INT;

  -- Vamos buscar o id do veterinário da consulta que queremos reagendar
  SELECT c.id_veterinario INTO v_id_vet 
  FROM Consultas AS c
  WHERE c.id_consulta = p_id_consulta;
  -- Vamos buscar o id do animal da consulta que queremos reagendar
  SELECT c.id_animal INTO v_id_animal 
  FROM Consultas AS c
  WHERE c.id_consulta = p_id_consulta;

  -- Verificar se o reagendamento é válido 
  IF NOT fn_agendamento_valido(v_id_animal, v_id_vet, p_data, p_hora) THEN
      SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'O reagendamento não é válido.';
  END IF;


  UPDATE Consultas AS c
     SET c.dia_consulta = p_data, c.hora_inicio = p_hora , c.data_marcacao = CURDATE() , c.id_rececionista = p_id_rececionista
   WHERE c.id_consulta = p_id_consulta AND c.estado = 'agendada';

  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A consulta não está agendada ou já está marcada para essa data e hora.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- P4. Cancelar uma consulta                                  (RM02, RC16, RC17)
-- A consulta não é apagada, muda de estado. O motivo segue na variável de sessão
-- que o gatilho de auditoria lê.
--   CALL sp_cancelar_consulta(23, 'Cliente pediu para desmarcar');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_cancelar_consulta (
  IN p_id_consulta INT, IN p_motivo VARCHAR(255))
BEGIN
  SET @motivo_cancelamento = p_motivo;

  UPDATE Consultas AS c
     SET c.estado = 'cancelada'
   WHERE c.id_consulta = p_id_consulta AND c.estado = 'agendada';

  IF ROW_COUNT() = 0 THEN
    SET @motivo_cancelamento = NULL;
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode cancelar uma consulta agendada.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- P5. Registar o resultado de uma consulta                   (RM05)
--   CALL sp_registar_resultado(24, 4.45, 'Sem alterações.');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_registar_resultado (
  IN p_id_consulta INT, IN p_peso DECIMAL(6,2), IN p_relatorio TEXT)
BEGIN
  UPDATE Consultas AS c
     SET c.peso_animal = p_peso, c.relatorio = p_relatorio, c.estado = 'realizada'
   WHERE c.id_consulta = p_id_consulta AND c.estado = 'agendada';

  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode registar o resultado de uma consulta agendada.';
  END IF;
END $$



-- ------------------------------------------------------------------------------
-- P6.1 Atualizar o preço total da consulta com o preço total da receita
-- Este procedimento serve como auxiliar ao P6 para atualizar o preço de uma consulta , 
-- depois de ter sido passado uma receita.
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_atualizar_preco_consulta (IN p_id_consulta INT, IN p_id_receita INT)
BEGIN
  -- Coloca em v_preco_medicamentos o preço total da receita, que é a soma do preço unitário de cada medicamento 
  -- vezes a quantidade prescrita
  DECLARE v_preco_medicamentos DECIMAL(10,2) DEFAULT fn_get_preco_medicamentos(p_id_receita);

  -- Atualiza o valor total da consulta, somando-lhe o preço total da receita ao valor total atual da consulta
  UPDATE Consultas as C
     SET c.preco_consulta = c.preco_consulta + v_preco_medicamentos
   WHERE c.id_consulta = p_id_consulta;

   IF(ROW_COUNT() = 0) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Não foi possível atualizar o preço da consulta , pois esta não existe';
  END IF;
END $$


-- -----------------------------------------------------------------------------
-- P6. Passar a receita de uma consulta                       (RM06, RC11–RC13)
-- A receita e a baixa do stock são uma só transação: se faltar stock de um
-- medicamento, a receita inteira é recusada e nada fica gravado.
-- Os medicamentos chegam numa lista JSON, porque uma receita pode ter vários e
-- um procedimento não aceita uma tabela como parâmetro. JSON_TABLE transforma a
-- lista em linhas, que se usam como as de uma tabela.
--   CALL sp_passar_receita(22, '[
--     {"id": 3, "quantidade": 14, "dose": "1 comprimido", "frequencia": "de 12 em 12 h", "dias": 7},
--     {"id": 7, "quantidade": 1,  "dose": "5 gotas",      "frequencia": "de 24 em 24 h", "dias": 10}]');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_passar_receita (IN p_id_consulta INT, IN p_medicamentos JSON)
BEGIN
  DECLARE v_estado      VARCHAR(10);
  DECLARE v_receitados  INT;
  DECLARE v_encontrados INT;
  DECLARE v_em_falta    VARCHAR(60);
  DECLARE v_mensagem    VARCHAR(128);
  DECLARE v_id_receita INT;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  -- RC11: consulta já realizada e ainda sem receita. FOR UPDATE bloqueia a
  -- consulta, para não ser paga enquanto a receita está a ser passada.
  SELECT c.estado INTO v_estado
    FROM Consultas AS c
   WHERE c.id_consulta = p_id_consulta
     FOR UPDATE;
	IF (v_estado IS NULL OR v_estado <> 'realizada') THEN
		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = 'Só se pode passar receita numa consulta realizada e por pagar.';
	END IF;
  -- Verifica se já existe receita para a consulta (RC11). Se sim, não se pode passar outra.
  SELECT COUNT(*) INTO v_receitados
    FROM Receitas AS r
   WHERE r.id_consulta = p_id_consulta;
  IF v_receitados > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A consulta já tem uma receita.';
  END IF;

  -- Os medicamentos existem (RD13) e há stock de todos (RC12)? FOR UPDATE OF m
  -- bloqueia-os, para outra receita não gastar o mesmo stock ao mesmo tempo.
  SELECT COUNT(*), MIN(IF(m.stock < j.quantidade, m.nome_comercial, NULL))
    INTO v_encontrados, v_em_falta
    FROM JSON_TABLE(p_medicamentos, '$[*]' COLUMNS (
           id          INT  PATH '$.id',
           quantidade  INT  PATH '$.quantidade')) AS j
    JOIN Medicamentos AS m 
      ON m.id_medicamento = j.id
     FOR UPDATE OF m;
  IF v_encontrados = 0 OR v_encontrados <> JSON_LENGTH(p_medicamentos) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A receita está vazia ou tem um medicamento que não existe.';
  END IF;
  IF v_em_falta IS NOT NULL THEN
    SET v_mensagem = CONCAT('Receita recusada: não há stock suficiente de ', v_em_falta, '.');
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_mensagem;
  END IF;

  INSERT INTO Receitas (id_consulta)
  VALUES (p_id_consulta);
  -- Vai buscar o ultimo ID inserido para usar na tabela Prescricoes
  SET v_id_receita = LAST_INSERT_ID();

  -- RD14: o preço unitário é o do medicamento neste dia.
  INSERT INTO Prescricoes (id_receita, id_medicamento, quantidade, dose, frequencia,
                       duracao_dias, preco_unitario)
  SELECT v_id_receita, m.id_medicamento, j.quantidade, j.dose, j.frequencia,
         j.dias, m.preco_atual
    FROM JSON_TABLE(p_medicamentos, '$[*]' COLUMNS (
           id          INT          PATH '$.id',
           quantidade  INT          PATH '$.quantidade',
           dose        VARCHAR(30)  PATH '$.dose',
           frequencia  VARCHAR(30)  PATH '$.frequencia',
           dias        INT          PATH '$.dias')) 
    AS j
    JOIN Medicamentos AS m 
      ON m.id_medicamento = j.id;

  UPDATE Medicamentos AS m
    JOIN Prescricoes AS p 
      ON p.id_medicamento = m.id_medicamento
     SET m.stock = m.stock - p.quantidade
   WHERE p.id_receita = v_id_receita;


   CALL sp_atualizar_preco_consulta(p_id_consulta,v_id_receita);

  COMMIT;
END $$

-- -----------------------------------------------------------------------------
-- P7. Entrada de unidades de um medicamento                  (RM09)
--   CALL sp_entrada_stock(4, 50);
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_entrada_stock (IN p_id_medicamento INT, IN p_quantidade INT)
BEGIN
  IF (p_quantidade IS NULL OR p_quantidade <= 0) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A quantidade tem de ser maior do que zero.';
  END IF;

  UPDATE Medicamentos AS m
     SET m.stock = m.stock + p_quantidade
   WHERE m.id_medicamento = p_id_medicamento;

  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'O medicamento não existe.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- P8. Registar o pagamento de uma consulta                   (RM10, RC14, RC15)
-- O valor é calculado por F1; quem regista só indica o método.
--   CALL sp_registar_pagamento(17, 'mbway');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_registar_pagamento (
  IN p_id_consulta INT, IN p_metodo ENUM('numerario','multibanco','mbway')
)
BEGIN
  UPDATE Consultas AS c
     SET c.estado           = 'paga',
         c.data_pagamento   = CURDATE(),
         c.metodo_pagamento = p_metodo
   WHERE c.id_consulta = p_id_consulta AND c.estado = 'realizada';

  -- Row count verifica o número de colunas afetadas pela instrução anterior
  IF ROW_COUNT() = 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Só se pode pagar uma consulta realizada e ainda por pagar.';
  END IF;
END $$

-- -----------------------------------------------------------------------------
-- P9. Consultas e faturação de um período                    (RM14)
-- Por especialidade e veterinário. As vistas não têm parâmetros, por isso o
-- período é escolhido aqui.
--   CALL sp_faturacao_periodo('2026-01-01', '2026-12-31');
-- -----------------------------------------------------------------------------
CREATE PROCEDURE sp_faturacao_periodo (IN p_inicio DATE, IN p_fim DATE)
BEGIN
  SELECT especialidade,
         veterinario,
         COUNT(*)            AS NumeroConsultas,
         SUM(valor_total)    AS TotalFaturado,
         SUM(valor_recebido) AS TotalRecebido
    FROM vw_faturacao
   WHERE data BETWEEN p_inicio AND p_fim
   GROUP BY id_especialidade, especialidade, id_veterinario, veterinario
   ORDER BY especialidade, veterinario;
END $$

DELIMITER ;

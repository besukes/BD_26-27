-- =============================================================================
-- VetCare — 5.6 Tradução das interrogações do utilizador para SQL
-- Uma secção por requisito de exploração (RM01–RM20, folha "Requisitos de
-- manipulação" do plano). Os parâmetros que o utilizador escolhe (dia, período,
-- localidade, especialidade...) são variáveis de sessão definidas no início de
-- cada secção, para que o script corra de uma ponta à outra e se possa mudar o
-- valor sem tocar na interrogação.
--
-- Parte A: interrogações de consulta (só SELECT), RM03–RM20.
-- Parte B: operações de manipulação (INSERT/UPDATE), RM01, RM02, RM05, RM06,
--          RM09 e RM10. Corre dentro de uma transação que termina em ROLLBACK,
--          para o script poder ser repetido sem alterar os dados de teste.
-- Autor(es):
-- =============================================================================

USE VetCare;

-- =============================================================================
-- PARTE A — Interrogações
-- =============================================================================

-- -----------------------------------------------------------------------------
-- RM03. Encontrar a ficha de um animal pelo número, pelo nome, pelo microchip
--       ou pelo NIF do cliente. Basta preencher um dos critérios; os outros
--       ficam a NULL. A pesquisa por nome aceita o início do nome.
-- -----------------------------------------------------------------------------
SET @id_animal = NULL, @nome_animal = 'Bol', @microchip = NULL, @nif_cliente = NULL;

SELECT id_animal, animal, especie, sexo, idade_anos, microchip, estado,
       cliente, nif_cliente, telefones, localidade
  FROM vw_ficha_animal
 WHERE (@id_animal   IS NULL OR id_animal   = @id_animal)
   AND (@nome_animal IS NULL OR animal      LIKE CONCAT(@nome_animal, '%'))
   AND (@microchip   IS NULL OR microchip   = @microchip)
   AND (@nif_cliente IS NULL OR nif_cliente = @nif_cliente);

-- Pelo NIF do cliente (todos os animais desse cliente):
SET @nif_cliente = '234567891';
SELECT id_animal, animal, especie, estado, cliente, telefones
  FROM vw_ficha_animal
 WHERE nif_cliente = @nif_cliente;

-- -----------------------------------------------------------------------------
-- RM04. Consultas agendadas para um dado dia, por veterinário e por hora.
-- -----------------------------------------------------------------------------
SET @dia = '2026-12-21';

SELECT veterinario, hora_inicio, animal, especie, cliente, telefones_cliente, motivo
  FROM vw_agenda
 WHERE dia_consulta = @dia
 ORDER BY veterinario, hora_inicio;

-- -----------------------------------------------------------------------------
-- RM07. Histórico clínico de um animal, por ordem cronológica.
-- -----------------------------------------------------------------------------
SET @id_animal = 1;

SELECT dia_consulta, hora_consulta, veterinario, especialidade, motivo, peso_animal, relatorio,
       medicamento, quantidade, dose, frequencia, duracao
  FROM vw_historico_clinico
 WHERE id_animal = @id_animal
 ORDER BY dia_consulta, hora_consulta, medicamento;

-- -----------------------------------------------------------------------------
-- RM08. Stock atual de cada medicamento, e só os que estão abaixo do mínimo.
-- -----------------------------------------------------------------------------
SELECT nome_comercial, forma_farmaceutica, stock, stock_minimo, abaixo_minimo
  FROM vw_stock_medicamentos
 ORDER BY nome_comercial;

SELECT nome_comercial, stock, stock_minimo, em_falta
  FROM vw_stock_medicamentos
 WHERE abaixo_minimo
 ORDER BY em_falta DESC;

-- -----------------------------------------------------------------------------
-- RM11. Valor a pagar por uma consulta (preço da consulta + medicamentos).
-- -----------------------------------------------------------------------------
SET @id_consulta = 17;

SELECT id_consulta, especialidade, preco_consulta, custo_medicamentos, valor_total
  FROM vw_valor_consulta
 WHERE id_consulta = @id_consulta;

-- -----------------------------------------------------------------------------
-- RM12. Consultas realizadas que ainda não foram pagas, com cliente, animal e
--       valor em dívida; e o total em dívida por cliente.
-- -----------------------------------------------------------------------------
SELECT id_consulta, dia_consulta, dias_em_divida, cliente, nif_cliente, animal,
       veterinario, valor_em_divida
  FROM vw_consultas_por_pagar
 ORDER BY dia_consulta;

SELECT cliente, nif_cliente, COUNT(*) AS consultas, SUM(valor_em_divida) AS total_em_divida
  FROM vw_consultas_por_pagar
 GROUP BY nif_cliente , cliente
 ORDER BY total_em_divida DESC;

-- -----------------------------------------------------------------------------
-- RM13. Medicamentos mais receitados num período, com a quantidade total.
--       Ordenados pela quantidade fornecida; o número de receitas desempata.
-- -----------------------------------------------------------------------------
SET @inicio = '2026-01-01', @fim = '2026-12-31';

SELECT nome_comercial,
       SUM(quantidade)              AS quantidade_total,
       COUNT(DISTINCT id_consulta)  AS n_receitas,
       SUM(valor)                   AS valor_total
  FROM vw_medicamentos_receitados
 WHERE dia_consulta BETWEEN @inicio AND @fim
 GROUP BY id_medicamento, nome_comercial
 ORDER BY quantidade_total DESC, n_receitas DESC
 LIMIT 5;

-- -----------------------------------------------------------------------------
-- RM14. Por veterinário e por especialidade: número de consultas realizadas e
--       valor faturado num período. WITH ROLLUP dá o subtotal de cada
--       especialidade e o total geral (linhas com NULL).
-- -----------------------------------------------------------------------------
SET @inicio = '2026-01-01', @fim = '2026-12-31';

SELECT COALESCE(vf.especialidade, 'TOTAL')      AS especialidade,
       COALESCE(vf.veterinario,IF(vf.especialidade IS NULL, '', '(subtotal)')) AS veterinario,
       COUNT(*)               AS consultas,
       SUM(vf.valor_total)    AS faturado
FROM vw_faturacao AS vf
WHERE vf.dia_consulta BETWEEN @inicio AND @fim
GROUP BY vf.especialidade, vf.veterinario WITH ROLLUP;

-- -----------------------------------------------------------------------------
-- RM15. Clientes cujos animais (ativos) não têm consulta há mais de um ano,
--       para a clínica os voltar a contactar. Conta como "consulta" uma
--       consulta realizada ou paga; um cliente com consulta já agendada não
--       entra na lista. Clientes cujos animais nunca vieram também entram.
-- -----------------------------------------------------------------------------
SET @data_ref = CURDATE();

SELECT c.nif, c.nome AS cliente, c.email,
       (SELECT GROUP_CONCAT(t.telefone SEPARATOR ', ')
          FROM Telefones_Clientes t WHERE t.nif_cliente = c.nif) AS telefones,
       GROUP_CONCAT(DISTINCT a.nome ORDER BY a.nome SEPARATOR ', ') AS animais,
       MAX(co.dia_consulta) AS ultima_consulta
  FROM Clientes AS c
  JOIN Animais AS a         ON a.nif_dono = c.nif AND a.estado = 'ativo'
  LEFT JOIN Consultas AS co ON co.id_animal = a.id_animal
                       AND co.estado IN ('realizada', 'paga')
 WHERE NOT EXISTS (SELECT 1
                     FROM Consultas ag
                     JOIN Animais a2 ON a2.id_animal = ag.id_animal
                    WHERE a2.nif_dono = c.nif
                      AND ag.estado = 'agendada')
 GROUP BY c.nif, c.nome, c.email
HAVING MAX(co.dia_consulta) IS NULL
    OR MAX(co.dia_consulta) < @data_ref - INTERVAL 1 YEAR
 ORDER BY ultima_consulta;

-- -----------------------------------------------------------------------------
-- RM16. Animais que nunca foram consultados numa dada especialidade.
--       (Diferença: todos os animais menos os consultados nessa especialidade.)
-- -----------------------------------------------------------------------------
SET @especialidade = 'Dermatologia';

SELECT a.id_animal, a.nome AS animal, a.especie, c.nome AS cliente
  FROM Animais AS a
  JOIN Clientes AS c ON c.nif = a.nif_dono
 WHERE a.estado = 'ativo'
   AND NOT EXISTS (SELECT 1
                     FROM Consultas co
                     JOIN Veterinarios v   ON v.id_funcionario   = co.id_veterinario
                     JOIN Especialidades e ON e.id_especialidade = v.id_especialidade
                    WHERE co.id_animal = a.id_animal
                      AND co.estado IN ('realizada', 'paga')
                      AND e.designacao = @especialidade)
 ORDER BY a.nome;

-- -----------------------------------------------------------------------------
-- RM17. Medicamentos que nunca foram receitados.
-- -----------------------------------------------------------------------------
SELECT m.id_medicamento, m.nome_comercial, m.stock
  FROM Medicamentos AS m
 WHERE NOT EXISTS (SELECT 1 FROM Prescricoes AS p WHERE p.id_medicamento = m.id_medicamento)
 ORDER BY m.nome_comercial;

-- -----------------------------------------------------------------------------
-- RM18. Veterinários que nunca consultaram animais de clientes de uma dada
--       localidade (só contam consultas realizadas ou pagas).
-- -----------------------------------------------------------------------------
SET @localidade = 'Porto';

SELECT vv.id_veterinario, vv.veterinario, vv.especialidade
  FROM vw_veterinarios AS vv
 WHERE NOT EXISTS (SELECT 1
                     FROM Consultas AS co
                     JOIN Animais AS a              ON a.id_animal   = co.id_animal
                     JOIN Clientes AS c             ON c.nif  = a.nif_dono
                     JOIN CodigosPostais AS cp      ON cp.cod_postal = c.cod_postal
                    WHERE co.id_veterinario = vv.id_veterinario
                      AND co.estado IN ('realizada', 'paga')
                      AND cp.localidade = @localidade)
 ORDER BY vv.veterinario;

-- -----------------------------------------------------------------------------
-- RM19. Animais já consultados por todos os veterinários da clínica (divisão
--       relacional). Duas formas equivalentes:
--   (a) dupla negação: não existe veterinário que não o tenha consultado;
--   (b) contagem: n.º de veterinários distintos = n.º total de veterinários.
-- -----------------------------------------------------------------------------
SELECT a.id_animal, a.nome AS animal, c.nome AS cliente
  FROM Animais AS a
  JOIN Clientes AS c ON c.nif = a.nif_dono
 WHERE NOT EXISTS (SELECT 1
                     FROM Veterinarios AS v
                    WHERE NOT EXISTS (SELECT 1
                                        FROM Consultas AS co
                                       WHERE co.id_animal      = a.id_animal
                                         AND co.id_veterinario = v.id_funcionario
                                         AND co.estado IN ('realizada', 'paga')));

SELECT co.id_animal, a.nome AS animal, COUNT(DISTINCT co.id_veterinario) AS veterinarios
  FROM Consultas AS co
  JOIN Animais AS a ON a.id_animal = co.id_animal
 WHERE co.estado IN ('realizada', 'paga')
 GROUP BY co.id_animal, a.nome
HAVING COUNT(DISTINCT co.id_veterinario) = (SELECT COUNT(*) FROM Veterinarios);

-- -----------------------------------------------------------------------------
-- RM20. Consultas canceladas num período, com quem as cancelou e quando.
--       O período refere-se à data do cancelamento.
-- -----------------------------------------------------------------------------
SET @inicio = '2026-12-01', @fim = '2026-12-31';

SELECT id_consulta, data_consulta, hora_consulta, animal, veterinario,
       cancelada_por, data_cancelamento, motivo_cancelamento
  FROM vw_consultas_canceladas
 WHERE data_cancelamento >= @inicio
   AND data_cancelamento <  @fim + INTERVAL 1 DAY
 ORDER BY data_cancelamento;


-- =============================================================================
-- PARTE B — Operações de manipulação (corre numa transação desfeita no fim)
-- Precisa dos gatilhos de sql/gatilhos/gatilhos.sql, que validam as marcações,
-- preenchem o preço da consulta e escrevem a auditoria.
-- =============================================================================

START TRANSACTION;

-- -----------------------------------------------------------------------------
-- RM01. Registar um cliente novo com telefone e um animal; alterar e consultar.
-- -----------------------------------------------------------------------------
INSERT INTO Clientes (nif, nome, email, rua, cod_postal)
VALUES ('223344556', 'Rui Barbosa', 'rui.barbosa@mail.pt', 'Rua Nova, 5', '4700-001');
SET @novo_cliente = '223344556';

INSERT INTO Telefones_Clientes (nif_cliente, telefone) VALUES (@novo_cliente, '919998877');

INSERT INTO Animais (nome, especie,sexo, data_nascimento, microchip, nif_dono)
VALUES ('Faísca', 'Cão', 'feminino', '2025-02-14', '941000012345699', @novo_cliente);
SET @novo_animal = LAST_INSERT_ID();

UPDATE Clientes SET email = 'rui.b@mail.pt' WHERE nif = @novo_cliente;

SELECT animal, cliente, email_cliente, telefones FROM vw_ficha_animal WHERE id_animal = @novo_animal;

-- -----------------------------------------------------------------------------
-- RM02. Agendar, reagendar e cancelar uma consulta.
--       Antes de agendar, verifica-se se o veterinário e o animal estão livres
--       nesse dia e hora (RC10); a regra é imposta por gatilho.
--       As datas são relativas a hoje, para o script correr em qualquer dia.
-- -----------------------------------------------------------------------------
SET @dia = CURDATE() + INTERVAL 7 DAY, @hora = '11:00', @vet = 1, @rececionista = 5;
SET @preco_vet = (SELECT preco FROM Especialidades AS e JOIN Veterinarios AS v ON v.id_especialidade = e.id_especialidade WHERE v.id_funcionario = @vet);

SELECT COUNT(*) AS conflitos
  FROM Consultas AS co
 WHERE dia_consulta = @dia AND hora_inicio = @hora AND estado <> 'cancelada'
   AND (id_veterinario = @vet OR id_animal = @novo_animal);

INSERT INTO Consultas (dia_consulta, hora_inicio , motivo, id_animal, id_veterinario, id_rececionista, data_marcacao,preco_consulta)
VALUES (@dia, @hora, 'Primeira consulta', @novo_animal, @vet, @rececionista, CURDATE(),@preco_vet);
SET @nova_consulta = LAST_INSERT_ID();

-- reagendar
UPDATE Consultas SET dia_consulta = @dia + INTERVAL 1 DAY, hora_inicio = '10:30'
 WHERE id_consulta = @nova_consulta AND estado = 'agendada';

-- cancelar (nenhum registo é apagado, RC16); o gatilho regista quem cancelou (RC17)
SET @motivo_cancelamento = 'Teste RM02';
UPDATE Consultas SET estado = 'cancelada'
 WHERE id_consulta = @nova_consulta AND estado = 'agendada';

-- -----------------------------------------------------------------------------
-- RM05. O veterinário regista o resultado de uma consulta agendada.
-- -----------------------------------------------------------------------------
SET @id_consulta = 26;

UPDATE Consultas
   SET peso_animal = 13.30,
       relatorio = 'Entorse resolvida. Alta.',
       estado = 'realizada'
 WHERE id_consulta = @id_consulta AND estado = 'agendada';

-- -----------------------------------------------------------------------------
-- RM06. O veterinário passa a receita de uma consulta realizada (RC11) e o
--       stock baixa na mesma transação (RC12, RC13). O UPDATE só baixa o stock
--       se houver unidades suficientes; se não houver, a receita é desfeita.
-- -----------------------------------------------------------------------------
SET @id_medicamento = 6, @quantidade = 10;

INSERT INTO Receitas (id_consulta) VALUES (@id_consulta);
SET @id_receita = LAST_INSERT_ID();




INSERT INTO Prescricoes (id_receita, id_medicamento, quantidade, dose, frequencia, duracao, preco_unitario)
SELECT @id_receita, m.id_medicamento, @quantidade, '1 comprimido', 'de 24 em 24 h', 10, m.preco_atual
  FROM Consultas AS co, Medicamentos AS m
 WHERE co.id_consulta = @id_consulta AND co.estado = 'realizada'
   AND m.id_medicamento = @id_medicamento;

UPDATE Medicamentos SET stock = stock - @quantidade
 WHERE id_medicamento = @id_medicamento AND stock >= @quantidade;
-- ROW_COUNT() = 0 -> sem stock: a aplicação (ou o procedimento da 5.8) faz ROLLBACK.
SELECT ROW_COUNT() AS stock_atualizado;



-- -----------------------------------------------------------------------------
-- RM09. Entrada de novas unidades de um medicamento.
-- -----------------------------------------------------------------------------
UPDATE Medicamentos SET stock = stock + 50 WHERE id_medicamento = 4;



-- -----------------------------------------------------------------------------
-- RM10. Registar o pagamento de uma consulta realizada (RC14, RC15): o valor é
--       o calculado pela vista, não é escrito à mão.
-- -----------------------------------------------------------------------------
UPDATE Consultas AS co
  JOIN vw_valor_consulta AS vc ON vc.id_consulta = co.id_consulta
   SET co.estado = 'paga',
       co.data_pagamento = CURDATE(),
       co.metodo_pagamento = 'mbway'
 WHERE co.id_consulta = @id_consulta AND co.estado = 'realizada';

SELECT id_consulta, estado, metodo_pagamento FROM Consultas WHERE id_consulta = @id_consulta;
SELECT nome_comercial, stock FROM Medicamentos WHERE id_medicamento IN (4, 6);




-- RC17: registos de auditoria que os gatilhos escreveram nesta transação.
SELECT tabela, id_registo, operacao, detalhe
  FROM Auditorias
 WHERE data_hora >= CURDATE()
 ORDER BY id_auditoria;

ROLLBACK;

-- =============================================================================
-- VetCare — 5.7 Indexação
-- Índices criados a partir das interrogações da 5.6. A carga da VetCare é
-- sobretudo de leitura (cerca de 30 consultas novas por dia e muitas
-- pesquisas ao balcão e no consultório), por isso o custo extra de cada
-- índice nas escritas é pequeno face ao ganho nas leituras.
--
-- Índices que já existem sem ser preciso criá-los:
--   * chaves primárias (índice agrupado do InnoDB);
--   * chaves candidatas UNIQUE: Cliente.nif (RM03 por NIF),
--     Animal.microchip (RM03 por microchip), Veterinario.cedula_profissional,
--     Funcionario.nif/email, Especialidade.designacao (RM16);
--   * um índice por chave estrangeira, criado automaticamente pelo InnoDB
--     (p. ex. Receita.id_medicamento, usado em RM13 e RM17).
-- Quando um índice composto abaixo começa pela coluna de uma chave
-- estrangeira, o MySQL passa a usá-lo para a FK e apaga o índice automático,
-- por isso não ficam índices repetidos.
-- Autor(es):
-- =============================================================================

USE VetCare;

-- I1. Consultas por estado e data                    (RM04, RM12, RM14, RM20)
-- Quase todas as listagens filtram pelo estado ('agendada', 'realizada'...) e
-- por um dia ou período. Com (estado, data) o MySQL lê só o intervalo pedido
-- em vez de percorrer as ~7 500 consultas de cada ano.
CREATE INDEX idx_consulta_estado_data
    ON Consultas (estado, dia_consulta);

-- I2. Agenda de cada veterinário                     (RM02/RC10, RM14, RM18, RM19)
-- Verificar se o veterinário está livre num dia e hora (antes de agendar) e
-- as subinterrogações correlacionadas "consultas deste veterinário" usam a
-- igualdade em id_veterinario seguida de data e hora. Substitui o índice
-- automático da FK fk_consulta_veterinario.
CREATE INDEX idx_consulta_vet_data_hora
    ON Consultas (id_veterinario, dia_consulta, hora_inicio);

-- I3. Histórico de cada animal                       (RM07, RM15, RM16, RM19)
-- O histórico clínico é pedido por animal e ordenado por data e hora; o
-- índice devolve as linhas já pela ordem certa (sem filesort). Também serve
-- os NOT EXISTS por animal de RM16 e RM19 e o MAX(data) de RM15.
-- Substitui o índice automático da FK fk_consulta_animal.
CREATE INDEX idx_consulta_animal_data_hora
    ON Consultas (id_animal, dia_consulta, hora_inicio);

-- I4. Pesquisa de animais pelo nome                  (RM03)
-- A receção procura muitas vezes só pelo nome ("Bol..."). LIKE 'texto%'
-- (sem % no início) consegue usar um índice B-tree.
CREATE INDEX idx_animal_nome
    ON Animais (nome);

-- I5. Pesquisa de clientes pelo nome                 (RM01)
CREATE INDEX idx_cliente_nome
    ON Clientes (nome);

-- I6. Códigos postais por localidade                 (RM18)
-- RM18 parte da localidade para chegar aos clientes; sem índice seria uma
-- leitura completa de CodigoPostal (que, com a base de dados dos CTT, pode
-- ter milhares de linhas).
CREATE INDEX idx_codpostal_localidade
    ON CodigosPostais (localidade);

-- I7. Registo de auditoria por registo e operação    (RM20, RC17)
-- A auditoria só cresce (nunca se apaga nada). A vista de cancelamentos
-- procura, para cada consulta, o registo de cancelamento mais recente:
-- igualdade em (tabela, operacao, id_registo) e MAX(data_hora), que o índice
-- resolve lendo uma só entrada.
CREATE INDEX idx_auditoria_registo
    ON Auditorias (tabela, operacao, id_registo, data_hora);

-- -----------------------------------------------------------------------------
-- Verificação: índices criados por tabela.
-- -----------------------------------------------------------------------------
SELECT table_name AS tabela, index_name AS indice,
       GROUP_CONCAT(column_name ORDER BY seq_in_index) AS colunas,
       IF(non_unique = 0, 'sim', 'não') AS unico
  FROM information_schema.statistics
 WHERE table_schema = 'VetCare'
 GROUP BY table_name, index_name, non_unique
 ORDER BY table_name, index_name;

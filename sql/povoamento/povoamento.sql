-- =============================================================================
-- VetCare — 5.3 Povoamento da base de dados
-- Poucos registos por tabela, escolhidos para que cada interrogação da 5.6
-- (RM03–RM20) devolva um resultado com significado. Os dados são fictícios.
-- Data de referência dos dados: 19/12/2026 (consultas futuras = agendadas).
-- Autor(es):
-- =============================================================================

USE VetCare;

INSERT INTO CodigosPostais (cod_postal, localidade) VALUES
  ('4700-001', 'Braga'),
  ('4710-057', 'Braga'),
  ('4800-011', 'Guimarães'),
  ('4750-102', 'Barcelos'),
  ('4730-200', 'Vila Verde'),
  ('4000-007', 'Porto');

INSERT INTO Clientes (nif, nome, email, rua, cod_postal) VALUES
  ('234567891', 'Marta Fernandes',   'marta.fernandes@mail.pt', 'Rua do Souto, 12',          '4700-001'),
  ('245678912', 'João Pereira',      'joao.pereira@mail.pt',    'Av. da Liberdade, 230',     '4710-057'),
  ('256789123', 'Sofia Almeida',     NULL,                      'Rua de Santa Maria, 7',     '4800-011'),
  ('267891234', 'Ricardo Lopes',     'rlopes@mail.pt',          'Largo da Porta Nova, 3',    '4750-102'),
  ('278912345', 'Inês Carvalho',     'ines.c@mail.pt',          'Rua da Igreja, 45',         '4730-200'),
  ('289123456', 'Tiago Moreira',     NULL,                      'Rua D. Pedro V, 88',        '4700-001'),
  ('291234567', 'Helena Gomes',      'helena.gomes@mail.pt',    'Rua Gil Vicente, 19',       '4800-011'),
  ('212345678', 'Paulo Teixeira',    'pteixeira@mail.pt',       'Rua de Cedofeita, 150',     '4000-007');

INSERT INTO Telefones_Clientes (nif_cliente , telefone) VALUES
  ('234567891', '912345678'), ('234567891', '253111222'),
  ('245678912', '923456789'),
  ('256789123', '934567890'),
  ('267891234', '965678901'), ('267891234', '253333444'),
  ('278912345', '916789012'),
  ('289123456', '927890123'),
  ('291234567', '938901234'),
  ('212345678', '961234567');

INSERT INTO Animais (id_animal, nome, especie, sexo, data_nascimento, microchip, estado, nif_dono) VALUES
  (1,  'Bolinhas', 'Cão',       'masculino', '2018-04-02', '941000012345671', 'ativo',   '234567891'),
  (2,  'Tareco',   'Gato',      'masculino', '2020-09-15', '941000012345672', 'ativo',   '234567891'),
  (3,  'Riscas',   'Gato',      'feminino', '2021-02-11', '941000012345673', 'ativo',   '245678912'),
  (4,  'Max',      'Cão',       'masculino', '2019-07-30', '941000012345674', 'ativo',   '256789123'),
  (5,  'Luna',     'Cão',       'feminino', NULL,         NULL,              'ativo',   '256789123'),  -- adotada
  (6,  'Kiko',     'Papagaio',  'masculino', '2015-05-20', NULL,              'ativo',   '267891234'),
  (7,  'Nala',     'Gato',      'feminino', '2022-03-08', '941000012345677', 'ativo',   '278912345'),
  (8,  'Rex',      'Cão',       'masculino', '2016-01-12', '941000012345678', 'ativo',   '291234567'),
  (9,  'Pipoca',   'Coelho',    'feminino', '2024-06-01', NULL,              'ativo',   '289123456'),
  (10, 'Simba',    'Gato',      'masculino', '2021-11-23', '941000012345680', 'ativo',   '212345678'),
  (11, 'Thor',     'Cão',       'masculino', '2013-08-17', '941000012345681', 'inativo', '245678912'),  -- faleceu
  (12, 'Mia',      'Gato',      'feminino', '2023-01-05', '941000012345682', 'ativo',   '267891234');

INSERT INTO Especialidades (id_especialidade, designacao, preco) VALUES
  (1, 'geral', 30.00),
  (2, 'dermatologia',  45.00),
  (3, 'ortopedia',     55.00);

INSERT INTO Funcionarios (id_funcionario, nif, nome, email, data_admissao, funcao) VALUES
  (1, '201111111', 'Ana Ribeiro',     'ana.ribeiro@vetcare.pt',     '2012-09-01', 'veterinario'),
  (2, '202222222', 'Bruno Costa',     'bruno.costa@vetcare.pt',     '2017-02-15', 'veterinario'),
  (3, '203333333', 'Carla Mendes',    'carla.mendes@vetcare.pt',    '2019-05-06', 'veterinario'),
  (4, '204444444', 'Duarte Silva',    'duarte.silva@vetcare.pt',    '2021-10-01', 'veterinario'),
  (5, '205555555', 'Eva Martins',     'eva.martins@vetcare.pt',     '2015-03-02', 'rececionista'),
  (6, '206666666', 'Filipe Rocha',    'filipe.rocha@vetcare.pt',    '2020-01-13', 'rececionista'),
  (7, '207777777', 'Gabriela Sousa',  'gabriela.sousa@vetcare.pt',  '2023-06-19', 'rececionista'),
  (8, '208888888', 'Hugo Pereira',    'hugo.pereira@vetcare.pt',    '2016-11-07', 'armazem');

INSERT INTO Telefones_Funcionarios (id_funcionario, telefone) VALUES
  (1, '911000001'), (2, '911000002'), (3, '911000003'), (3, '253000003'),
  (4, '911000004'), (5, '911000005'), (6, '911000006'), (7, '911000007'),
  (8, '911000008');

INSERT INTO Veterinarios (id_funcionario, cedula_profissional, id_especialidade) VALUES
  (1, 'OMV-2841', 1),
  (2, 'OMV-4127', 1),
  (3, 'OMV-5093', 2),
  (4, 'OMV-6310', 3);

INSERT INTO Medicamentos (id_medicamento, nome_comercial, principio_ativo, forma_farmaceutica, preco_atual, stock, stock_minimo) VALUES
  (1,  'Milbemax',        'Milbemicina oxima + praziquantel', 'Comprimido',          8.50,  40, 10),
  (2,  'Frontline',       'Fipronil',                         'Pipeta (spot-on)',   12.90,  25, 10),
  (3,  'Amoxiclav Vet',   'Amoxicilina + ác. clavulânico',    'Comprimido',          0.90, 200, 50),
  (4,  'Metacam',         'Meloxicam',                        'Suspensão oral',     18.75,   6,  8),
  (5,  'Apoquel',         'Oclacitinib',                      'Comprimido',          2.10, 120, 30),
  (6,  'Rimadyl',         'Carprofeno',                       'Comprimido',          1.20,  15, 20),
  (7,  'Otomax',          'Gentamicina + betametasona',       'Gotas auriculares',  14.30,  12,  5),
  (8,  'Nobivac Rabies',  'Vacina antirrábica inativada',     'Injetável',          15.00,  30, 10),
  (9,  'Synulox',         'Amoxicilina',                      'Injetável',          22.00,   9,  5),
  (10, 'Cortavance',      'Aceponato de hidrocortisona',      'Spray cutâneo',      27.40,   4,  3);

-- Consultas: 2025 e 2026 realizadas/pagas, algumas realizadas por pagar,
-- canceladas e agendadas para a semana de 21/12/2026.
-- O preço é o da especialidade no dia da marcação. A consulta 2 é anterior à
-- subida da Dermatologia de 40 para 45 euros, por isso mantém os 40.
INSERT INTO Consultas (id_consulta, dia_consulta, hora_inicio, motivo, estado, peso_animal, relatorio,
                      id_animal, id_veterinario, id_rececionista, data_marcacao, preco_consulta,
                      data_pagamento, metodo_pagamento) VALUES
  (1,  '2025-03-10', '09:30', 'Vacinação antirrábica', 'paga',      18.50, 'Animal saudável. Vacina antirrábica administrada.',              1,  1, 5, '2025-03-01', 30.00, '2025-03-10', 'multibanco'),
  (2,  '2025-06-12', '10:00', 'Coceira persistente',   'paga',      18.20, 'Dermatite atópica. Inicia oclacitinib.',                         1,  3, 6, '2025-06-05', 40.00, '2025-06-12', 'mbway'),
  (3,  '2025-06-20', '11:00', 'Vacinação anual',       'paga',      32.00, 'Bom estado geral. Vacina administrada.',                         8,  2, 5, '2025-06-10', 30.00, '2025-06-20', 'numerario'),
  (4,  '2025-09-03', '15:00', 'Claudicação',           'paga',      19.00, 'Displasia ligeira da anca. Anti-inflamatório 20 dias.',          1,  4, 7, '2025-08-28', 55.00, '2025-09-03', 'multibanco'),
  (5,  '2025-11-15', '09:00', 'Check-up',              'paga',       4.30, 'Sem alterações.',                                                2,  1, 5, '2025-11-10', 30.00, '2025-11-15', 'numerario'),
  (6,  '2025-12-02', '16:30', 'Check-up anual',        'paga',       0.45, 'Plumagem e bico normais.',                                       6,  2, 6, '2025-11-25', 30.00, '2025-12-02', 'mbway'),
  (7,  '2026-01-14', '10:30', 'Diarreia',              'paga',      12.40, 'Gastroenterite. Antibiótico 7 dias e dieta.',                    4,  1, 5, '2026-01-13', 30.00, '2026-01-14', 'multibanco'),
  (8,  '2026-02-05', '14:00', 'Otite',                 'paga',      22.10, 'Otite externa bilateral. Gotas 10 dias.',                        5,  3, 6, '2026-01-30', 45.00, '2026-02-05', 'mbway'),
  (9,  '2026-03-18', '11:30', 'Vómitos',               'paga',       4.10, 'Gastrite. Antibiótico 5 dias.',                                  3,  2, 7, '2026-03-16', 30.00, '2026-03-18', 'numerario'),
  (10, '2026-04-22', '09:30', 'Dor articular',         'paga',      35.60, 'Artrose avançada. Analgesia e anti-inflamatório.',              11,  4, 5, '2026-04-15', 55.00, '2026-04-22', 'multibanco'),
  (11, '2026-05-10', '10:00', 'Check-up',              'paga',      18.30, 'Pele melhorou. Peso estável.',                                   1,  2, 6, '2026-05-02', 30.00, '2026-05-10', 'mbway'),
  (12, '2026-06-08', '15:30', 'Queda de pelo',         'paga',       4.25, 'Dermatite alérgica. Oclacitinib 20 dias.',                       7,  3, 5, '2026-06-01', 45.00, '2026-06-08', 'multibanco'),
  (13, '2026-07-01', '09:00', 'Vacinação',             'paga',      12.80, 'Vacina antirrábica administrada.',                               4,  2, 7, '2026-06-20', 30.00, '2026-07-01', 'numerario'),
  (14, '2026-07-15', '16:00', 'Desparasitação',        'paga',       4.40, 'Desparasitação interna e externa.',                             12,  1, 6, '2026-07-10', 30.00, '2026-07-15', 'mbway'),
  (15, '2026-08-20', '11:00', 'Check-up',              'cancelada', NULL,  NULL,                                                             10,  1, 5, '2026-08-01', 30.00, NULL,         NULL),
  (16, '2026-09-09', '10:30', 'Check-up',              'paga',       5.10, 'Sem alterações.',                                               10,  2, 6, '2026-09-01', 30.00,  '2026-09-09', 'numerario'),
  (17, '2026-10-05', '14:30', 'Dermatite',             'realizada', 18.70, 'Recidiva de dermatite atópica. Oclacitinib e antiparasitário.',  1,  3, 7, '2026-10-01', 45.00,  NULL,         NULL),
  (18, '2026-11-12', '09:30', 'Tosse',                 'realizada',  4.35, 'Traqueobronquite. Antibiótico 7 dias.',                          2,  1, 5, '2026-11-10', 30.00,  NULL,         NULL),
  (19, '2026-11-28', '10:00', 'Coxeia',                'realizada', 13.10, 'Entorse do carpo. Anti-inflamatório.',                           4,  4, 6, '2026-11-20', 55.00,  NULL,         NULL),
  (20, '2026-12-03', '15:00', 'Vacinação',             'cancelada', NULL,  NULL,                                                              5,  2, 7, '2026-11-25', 30.00, NULL,         NULL),
  (21, '2026-12-10', '11:30', 'Check-up',              'paga',       4.20, 'Sem alterações.',                                                3,  1, 5, '2026-12-01', 30.00,  '2026-12-10', 'multibanco'),
  (22, '2026-12-16', '09:00', 'Check-up',              'realizada',  0.46, 'Sem alterações.',                                                6,  1, 6, '2026-12-10', 30.00,  NULL,         NULL),
  (23, '2026-12-21', '09:00', 'Vacinação',             'agendada',  NULL,  NULL,                                                              7,  1, 5, '2026-12-15', 30.00, NULL,         NULL),
  (24, '2026-12-21', '09:30', 'Check-up',              'agendada',  NULL,  NULL,                                                             12,  1, 6, '2026-12-16', 30.00, NULL,         NULL),
  (25, '2026-12-21', '10:00', 'Prurido',               'agendada',  NULL,  NULL,                                                              5,  3, 7, '2026-12-17', 45.00, NULL,         NULL),
  (26, '2026-12-21', '11:00', 'Controlo de entorse',   'agendada',  NULL,  NULL,                                                              4,  4, 5, '2026-12-18', 55.00, NULL,         NULL),
  (27, '2026-12-21', '09:00', 'Vómitos',               'agendada',  NULL,  NULL,                                                              3,  2, 6, '2026-12-19', 30.00, NULL,         NULL),
  (28, '2026-12-22', '10:00', 'Check-up',              'agendada',  NULL,  NULL,                                                             10,  2, 5, '2026-12-19', 30.00, NULL,         NULL),
  (29, '2026-12-22', '14:00', 'Otite',                 'cancelada', NULL,  NULL,                                                              2,  3, 6, '2026-12-12', 45.00, NULL,         NULL),
  (30, '2026-12-23', '16:00', 'Desparasitação',        'agendada',  NULL,  NULL,                                                              1,  1, 7, '2026-12-19', 30.00, NULL,         NULL);

-- Receitas (só para consultas com receita associada). Cada receita tem uma ou mais prescrições (medicamentos receitados).
INSERT INTO Receitas (id_receita,id_consulta) VALUES
  (1,  1),
  (2,  2),
  (3,  3),
  (4,  4),
  (5,  7),
  (6,  8),
  (7,  9),
  (8, 10),
  (9, 12),
  (10,13),
  (11,14),
  (12,17),
  (13,18),
  (14,19);


INSERT INTO Prescricoes (id_receita, id_medicamento, quantidade, dose, frequencia, duracao , preco_unitario) VALUES
  (1,  8,  1, '1 dose',          'dose única',      1, 15.00),
  (2,  5, 30, '1 comprimido',    'de 24 em 24 h',  30,  2.00),
  (3,  8,  1, '1 dose',          'dose única',      1, 15.00),
  (4,  6, 20, '1 comprimido',    'de 24 em 24 h',  20,  1.20),
  (5,  3, 14, '1 comprimido',    'de 12 em 12 h',   7,  0.85),
  (6,  7,  1, '5 gotas',         'de 12 em 12 h',  10, 14.30),
  (7,  3, 10, '1/2 comprimido',  'de 12 em 12 h',   5,  0.90),
  (8, 4,  1, '0,1 ml/kg',       'de 24 em 24 h',  30, 18.75),
  (8, 6, 30, '1 comprimido',    'de 24 em 24 h',  30,  1.20),
  (9, 5, 20, '1/2 comprimido',  'de 24 em 24 h',  20,  2.10),
  (10, 8,  1, '1 dose',          'dose única',      1, 15.00),
  (11, 1,  1, '1 comprimido',    'dose única',      1,  8.50),
  (11, 2,  1, '1 pipeta',        'dose única',      1, 12.90),
  (12, 5, 30, '1 comprimido',    'de 24 em 24 h',  30,  2.10),
  (12, 2,  1, '1 pipeta',        'dose única',      1, 12.90),
  (13, 3, 14, '1/2 comprimido',  'de 12 em 12 h',   7,  0.90),
  (14, 4,  1, '0,1 ml/kg',       'de 24 em 24 h',  10, 18.75);

-- Registo de auditoria histórico (daqui para a frente é preenchido pelos gatilhos).
INSERT INTO Auditorias (tabela, id_registo, operacao, detalhe, utilizador, data_hora) VALUES
  ('Consultas',    15, 'cancelamento', 'Cliente pediu para desmarcar',          'rececao_eva@localhost',     '2026-08-18 17:42:10'),
  ('Consultas',    20, 'cancelamento', 'Animal com febre, adiada pelo cliente', 'rececao_gabriela@localhost','2026-12-02 09:15:03'),
  ('Consultas',    29, 'cancelamento', 'Veterinária de férias',                 'rececao_filipe@localhost',  '2026-12-18 12:01:47'),
  ('Consultas',    21, 'pagamento',    'Pagamento de 30.00 (multibanco)',       'rececao_eva@localhost',     '2026-12-10 11:58:20'),
  ('Medicamentos',  5, 'stock',        'Entrada de 100 unidades',               'armazem_hugo@localhost',    '2026-11-02 08:30:00'),
  ('Medicamentos',  4, 'stock',        'Saída de 1 unidade (receita 19)',       'vet_duarte@localhost',      '2026-11-28 10:25:31');

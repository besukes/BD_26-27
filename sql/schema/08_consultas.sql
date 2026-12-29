-- VetCare — Consultas (marcação, resultado clínico e pagamento)
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD09–RD11, RD16: consulta, com o rececionista que a marcou e o pagamento
-- (atributo composto opcional: valor, data e método).
-- preco é o preço da especialidade no momento da marcação: se a especialidade
-- mudar de preço, as consultas já marcadas mantêm o seu.
-- Peso e relatório só são preenchidos quando a consulta é realizada.
CREATE TABLE IF NOT EXISTS Consultas (
  id_consulta       INT           NOT NULL AUTO_INCREMENT,
  dia_consulta      DATE          NOT NULL,
  hora_inicio       TIME          NOT NULL,
  motivo            VARCHAR(50)   NOT NULL,
  estado            ENUM('agendada','realizada','paga','cancelada')
                                  NOT NULL DEFAULT 'agendada',
  peso_animal       DECIMAL(6,2)  NULL,
  relatorio         TEXT          NULL,
  id_animal         INT           NOT NULL,
  id_veterinario    INT           NOT NULL,
  id_rececionista   INT           NOT NULL,
  data_marcacao     DATE          NOT NULL,
  preco_consulta    DECIMAL(8,2)  NOT NULL,
  data_pagamento    DATE          NULL,
  metodo_pagamento  ENUM('numerario','multibanco','mbway') NULL,
  PRIMARY KEY (id_consulta),
  CONSTRAINT fk_consulta_animal FOREIGN KEY (id_animal)
    REFERENCES Animais (id_animal),
  CONSTRAINT fk_consulta_veterinario FOREIGN KEY (id_veterinario)
    REFERENCES Veterinarios (id_funcionario),
  CONSTRAINT fk_consulta_rececionista FOREIGN KEY (id_rececionista)
    REFERENCES Funcionarios (id_funcionario),
  CONSTRAINT ck_consulta_peso CHECK (peso_animal IS NULL OR peso_animal > 0),
  CONSTRAINT ck_consulta_preco CHECK (preco_consulta > 0),
  CONSTRAINT ck_consulta_marcacao CHECK (data_marcacao <= dia_consulta),
  -- realizada/paga => peso e relatório preenchidos
  CONSTRAINT ck_consulta_resultado CHECK (
    estado IN ('agendada','cancelada')
    OR (peso_animal IS NOT NULL AND relatorio IS NOT NULL)),
  -- paga <=> pagamento completo (RD16, RC15)
  CONSTRAINT ck_consulta_pagamento CHECK (
    (estado = 'paga'  AND valor_pago IS NOT NULL AND valor_pago > 0
                      AND data_pagamento IS NOT NULL AND metodo_pagamento IS NOT NULL)
    OR (estado <> 'paga' AND valor_pago IS NULL
                         AND data_pagamento IS NULL AND metodo_pagamento IS NULL))
) ENGINE = InnoDB;

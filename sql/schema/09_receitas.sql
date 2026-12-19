-- VetCare — Receitas (medicamentos receitados em cada consulta)
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD12–RD14: receita = medicamentos receitados numa consulta (no máximo uma
-- receita por consulta, por isso a receita é identificada pela consulta).
CREATE TABLE IF NOT EXISTS Receita (
  id_consulta       INT           NOT NULL,
  id_medicamento    INT           NOT NULL,
  quantidade        INT           NOT NULL,
  dose              VARCHAR(30)   NOT NULL,   -- p. ex. '1 comprimido', '5 ml'
  frequencia        VARCHAR(30)   NOT NULL,   -- p. ex. 'de 12 em 12 h'
  duracao_dias      INT           NOT NULL,
  preco_unitario    DECIMAL(8,2)  NOT NULL,   -- preço praticado nesse dia
  PRIMARY KEY (id_consulta, id_medicamento),
  CONSTRAINT fk_receita_consulta FOREIGN KEY (id_consulta)
    REFERENCES Consulta (id_consulta),
  CONSTRAINT fk_receita_medicamento FOREIGN KEY (id_medicamento)
    REFERENCES Medicamento (id_medicamento),
  CONSTRAINT ck_receita_quantidade CHECK (quantidade > 0),
  CONSTRAINT ck_receita_duracao CHECK (duracao_dias > 0),
  CONSTRAINT ck_receita_preco CHECK (preco_unitario > 0)
) ENGINE = InnoDB;

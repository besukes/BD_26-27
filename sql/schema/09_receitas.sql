-- VetCare — Receitas (medicamentos receitados em cada consulta)
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD12–RD14: receita = medicamentos receitados numa consulta (no máximo uma
-- receita por consulta, por isso a receita é identificada pela consulta).
CREATE TABLE IF NOT EXISTS Receitas (
  id_receita  INT   NOT NULL AUTO_INCREMENT,
  id_consulta INT   NOT NULL,
  PRIMARY KEY (id_receita),
  UNIQUE KEY uq_receita_consulta (id_consulta),
  CONSTRAINT fk_receita_consulta FOREIGN KEY (id_consulta)
    REFERENCES Consultas (id_consulta) ON DELETE CASCADE
) ENGINE = InnoDB;


CREATE TABLE IF NOT EXISTS Prescricoes(
  id_receita      INT           NOT NULL,
  id_medicamento  INT           NOT NULL,
  quantidade      INT           NOT NULL  DEFAULT 1,
  dose            VARCHAR(30)   NOT NULL,    -- p. ex. '1 comprimido', '5 ml'
  duracao         INT           NOT NULL,
  frequencia      VARCHAR(30)   NOT NULL,    -- p. ex. 'de 12 em 12 h'
  preco_unitario  DECIMAL(8,2)  NOT NULL,    -- preço praticado nesse dia
  PRIMARY KEY (id_receita, id_medicamento),
  CONSTRAINT fk_prescricao_receita FOREIGN KEY (id_receita)
    REFERENCES Receitas (id_receita) ON DELETE CASCADE,
  CONSTRAINT fk_prescricao_medicamento FOREIGN KEY (id_medicamento)
    REFERENCES Medicamentos (id_medicamento) ON DELETE CASCADE,
  CONSTRAINT ck_prescricao_quantidade CHECK (quantidade > 0),
  CONSTRAINT ck_prescricao_duracao CHECK (duracao > 0),
  CONSTRAINT ck_prescricao_preco CHECK (preco_unitario > 0)
)

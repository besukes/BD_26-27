-- VetCare — Veterinários
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD07: veterinário é um funcionário (relacionamento "É", 1:1) com cédula
-- profissional (chave candidata, RC07) e uma e uma só especialidade.
CREATE TABLE IF NOT EXISTS Veterinarios (
  id_funcionario       INT          NOT NULL,
  cedula_profissional  VARCHAR(10)  NOT NULL,
  id_especialidade     INT          NOT NULL,
  PRIMARY KEY (id_funcionario),
  UNIQUE KEY uq_veterinario_cedula (cedula_profissional),
  CONSTRAINT fk_vet_funcionario FOREIGN KEY (id_funcionario)
    REFERENCES Funcionarios (id_funcionario),
  CONSTRAINT fk_vet_especialidade FOREIGN KEY (id_especialidade)
    REFERENCES Especialidades (id_especialidade)
) ENGINE = InnoDB;

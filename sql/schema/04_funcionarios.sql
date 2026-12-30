-- VetCare — Funcionários e respetivos telefones
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD06: funcionário (veterinário, rececionista ou responsável de armazém).
CREATE TABLE IF NOT EXISTS Funcionarios (
  id_funcionario  INT          NOT NULL AUTO_INCREMENT,
  nif             CHAR(9)      NOT NULL,
  nome            VARCHAR(45)  NOT NULL,
  email           VARCHAR(100) NOT NULL,
  data_admissao   DATE         NOT NULL,
  funcao          ENUM('veterinario','rececionista','armazem') NOT NULL,
  PRIMARY KEY (id_funcionario),
  UNIQUE KEY uq_funcionario_nif (nif),
  UNIQUE KEY uq_funcionario_email (email),
  CONSTRAINT ck_funcionario_nif CHECK (nif REGEXP '^[0-9]{9}$')
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS Telefones_Funcionarios (
  id_funcionario    INT             NOT NULL,
  telefone          VARCHAR(15)     NOT NULL,
  PRIMARY KEY (id_funcionario, telefone),
  CONSTRAINT fk_telfunc_funcionario FOREIGN KEY (id_funcionario)
    REFERENCES Funcionarios (id_funcionario) ON DELETE CASCADE
) ENGINE = InnoDB;

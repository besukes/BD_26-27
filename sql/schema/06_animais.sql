-- VetCare — Animais
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD04/RD05: animal pertence a um e um só cliente.
-- Raça, data de nascimento e microchip são opcionais; microchip é chave candidata.
CREATE TABLE IF NOT EXISTS Animais (
  id_animal        INT          NOT NULL AUTO_INCREMENT,
  nome             VARCHAR(30)  NOT NULL,
  especie          VARCHAR(50)  NOT NULL,
  sexo             ENUM('masculino','feminino') NOT NULL,
  data_nascimento  DATE         NULL,
  microchip        VARCHAR(15)     NULL,
  estado           ENUM('ativo','inativo') NOT NULL DEFAULT 'ativo',
  nif_dono       CHAR(9)      NOT NULL,
  PRIMARY KEY (id_animal),
  UNIQUE KEY uq_animal_microchip (microchip),
  CONSTRAINT fk_animal_cliente FOREIGN KEY (nif_dono)
    REFERENCES Clientes (nif) ON DELETE CASCADE
) ENGINE = InnoDB;

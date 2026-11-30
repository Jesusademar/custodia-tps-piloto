-- EJECUTE ESTE ARCHIVO EN LA BASE "postgres" DESDE pgAdmin.
-- Es el primer paso: crea la base independiente del TPS.
-- Si pgAdmin indica que ya existe, no ejecute este archivo de nuevo.

create database tps_encomiendas
  with owner = postgres
       encoding = 'UTF8'
       template = template0;

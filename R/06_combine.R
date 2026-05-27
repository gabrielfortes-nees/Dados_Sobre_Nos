# 06_combine.R
# Junta as 5 fontes (2024, 2019, 2015, 2012, consolidado longitudinal) num
# unico dataset tidy, classifica geografia, padroniza grupo etario e exporta
# parquet final em dados_tratados/pense_saude_mental_long.parquet.

source(file.path("R", "00_setup.R"))
source(file.path("R", "_helpers_pense.R"))

# Roda os leitores (cada um produz seu _snap_*.rds)
# Para iteracao mais rapida no futuro, comente os source() e leia o RDS direto.
cat(">> Rodando leitor 2024\n");  source("R/01_read_pense_2024.R")
cat(">> Rodando leitor 2019\n");  source("R/02_read_pense_2019.R")
cat(">> Rodando leitor 2015\n");  source("R/03_read_pense_2015.R")
cat(">> Rodando leitor 2012\n");  source("R/04_read_pense_2012.R")
cat(">> Rodando leitor consolidado\n"); source("R/05_read_consolidado.R")

# Para "sem_amigos" 2012/2015/2019 nas capitais, ficamos com o consolidado
# (que e a publicacao oficial longitudinal). Removemos as linhas duplicadas
# das fontes individuais.
dados_2012 <- dados_2012 %>%
  filter(!(indicador_id == "sem_amigos" &
           str_detect(geo_nome, regex("^Total das Capitais$|^Porto Velho$|^Rio Branco$|^Manaus$|^Boa Vista$|^Belém$|^Macapá$|^Palmas$|^São Luís$|^Teresina$|^Fortaleza$|^Natal$|^João Pessoa$|^Recife$|^Maceió$|^Aracaju$|^Salvador$|^Belo Horizonte$|^Vitória$|^Rio de Janeiro$|^São Paulo$|^Curitiba$|^Florianópolis$|^Porto Alegre$|^Campo Grande$|^Cuiabá$|^Goiânia$|^Distrito Federal$"))))

dados_2015 <- dados_2015 %>%
  filter(!(indicador_id == "sem_amigos" & geo_nivel_raw == "capital"))

# 2019 nao tem "sem_amigos" em dados_2019 (excluimos a sheet 12.1 no leitor).

# Junta tudo
bruto <- bind_rows(
  dados_2024 %>% mutate(ano_fonte = "2024"),
  dados_2019 %>% mutate(ano_fonte = "2019"),
  dados_2015 %>% mutate(ano_fonte = "2015"),
  dados_2012 %>% mutate(ano_fonte = "2012"),
  dados_cons %>% mutate(ano_fonte = "consolidado")
)

cat("\n[combine] Linhas brutas:", nrow(bruto), "\n")
cat("[combine] Por (ano, indicador):\n")
print(bruto %>% count(ano, indicador_id) %>% pivot_wider(names_from = ano, values_from = n))

# Classifica geografia usando dica de sheet de origem para casos ambiguos (RJ, SP)
cls <- classificar_geo(bruto$geo_nome, dica_raw = bruto$geo_nivel_raw)
bruto <- bruto %>%
  mutate(
    geo_nivel  = cls$nivel,
    geo_codigo = cls$codigo,
    geo_nome_padronizado = cls$nome
  )

cat("\n[combine] Resultado da classificacao de geo:\n")
print(table(bruto$geo_nivel, useNA = "ifany"))

# Lista quaisquer geo_nome que ficaram como "outro"
desconhecidos <- bruto %>% filter(geo_nivel == "outro") %>% distinct(geo_nome)
if (nrow(desconhecidos) > 0) {
  cat("[combine] Geo nao classificado (atencao!):\n")
  print(desconhecidos)
}

# Padroniza grupo_idade: 9° ano EF para 2012/15/19, e o marcador do 2024
final <- bruto %>%
  mutate(
    grupo_idade = case_when(
      ano %in% c(2012, 2015, 2019)             ~ "9_ano_ef",
      ano == 2024 & is.na(grupo_idade_marcador) ~ "13_17",
      ano == 2024 & str_detect(grupo_idade_marcador, "13.*17") ~ "13_17",
      ano == 2024 & str_detect(grupo_idade_marcador, "13.*15") ~ "13_15",
      ano == 2024 & str_detect(grupo_idade_marcador, "16.*17") ~ "16_17",
      TRUE ~ NA_character_
    )
  ) %>%
  # Anexa labels e janelas dos indicadores
  left_join(INDICADORES_SM, by = "indicador_id") %>%
  select(ano, indicador_id, indicador_label, janela_temporal,
         geo_nivel, geo_codigo, geo_nome = geo_nome_padronizado,
         grupo_idade, sexo, dep_admin,
         valor, ic_inf, ic_sup, cv,
         fonte_arquivo, ano_fonte) %>%
  arrange(indicador_id, ano, geo_nivel, geo_nome, sexo, dep_admin)

cat("\n[combine] Linhas finais:", nrow(final), "\n")
cat("[combine] Cobertura por (indicador, ano):\n")
print(final %>% count(indicador_id, ano) %>%
      pivot_wider(names_from = ano, values_from = n, values_fill = 0))

# Brasil e regioes aparecem em duas sheets da PeNSE 2024 (sheet .1 regiao e
# sheet .2 que tambem comeca por Brasil + regioes antes das UFs). Mesmos valores;
# basta dedupe pela chave completa. Verificamos antes que valores sao identicos.
chave <- c("indicador_id","ano","geo_nivel","geo_codigo","geo_nome",
           "grupo_idade","sexo","dep_admin")

discrepancias <- final %>%
  group_by(across(all_of(chave))) %>%
  summarise(n = n(), n_v = n_distinct(round(valor, 6)),
            .groups = "drop") %>%
  filter(n > 1, n_v > 1)
if (nrow(discrepancias) > 0) {
  cat("[combine] ATENCAO: duplicatas com VALORES DIFERENTES na chave:\n")
  print(head(discrepancias, 10))
} else {
  cat("[combine] OK: duplicatas (se houver) tem valores identicos.\n")
}

final <- final %>% distinct(across(all_of(chave)), .keep_all = TRUE)
cat("[combine] Linhas apos dedupe:", nrow(final), "\n")

dup_final <- final %>% count(across(all_of(chave))) %>% filter(n > 1)
if (nrow(dup_final) > 0) stop("Ainda ha duplicatas apos dedupe!")

# Salva parquet
arquivo_final <- file.path(DIR_TIDY, "pense_saude_mental_long.parquet")
arrow::write_parquet(final, arquivo_final)
cat("[combine] Salvo:", arquivo_final, "tamanho:",
    file.size(arquivo_final) / 1024, "KB\n")

# Salva tambem csv pra inspecao humana
arquivo_csv <- file.path(DIR_TIDY, "pense_saude_mental_long.csv")
write.csv(final, arquivo_csv, row.names = FALSE, fileEncoding = "UTF-8")
cat("[combine] CSV de inspecao:", arquivo_csv, "\n")

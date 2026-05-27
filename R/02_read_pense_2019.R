# 02_read_pense_2019.R
# PeNSE 2019, 9° ano EF, Tema 12 (Saude Mental).
# Arquivo: Tema_12_Saude_Mental.xls com 7 sheets (12.1 a 12.7).
# Cada sheet cobre Total das Capitais + 26 capitais + DF.

source(file.path("R", "00_setup.R"))
source(file.path("R", "_helpers_pense.R"))

ARQ_2019 <- path(DIR_BRUTOS, "pense_2019_9ano", "Tema_12_Saude_Mental.xls")

# Sheet 12.1 (sem_amigos) tem layout reduzido (so total) no arquivo 2019.
# O indicador sem_amigos vem do consolidado longitudinal (com sexo e dep admin).
IND_2019 <- c(
  "12.2" = "preocupado",
  "12.3" = "triste",
  "12.4" = "ninguem_preocupava",
  "12.5" = "irritado",
  "12.6" = "vida_nao_vale",
  "12.7" = "autoaval_sm_negativa"
)

ler_sheet_2019 <- function(arquivo, sheet) {
  ind_id <- IND_2019[[sheet]]
  if (is.null(ind_id)) stop("Sheet desconhecida: ", sheet)
  df <- ler_pense_layout_padrao(arquivo, sheet, com_grupo_idade = FALSE)
  df <- df %>% mutate(ano = 2019L, indicador_id = ind_id,
                      fonte_arquivo = basename(arquivo),
                      geo_nivel_raw = "capital",
                      cv = NA_real_)
  df
}

sheets_2019 <- names(IND_2019)
dados_2019 <- map_dfr(sheets_2019, function(sh) {
  cat("[2019] lendo sheet:", sh, "\n")
  ler_sheet_2019(ARQ_2019, sh)
})

cat("[2019] Linhas:", nrow(dados_2019), "\n")
cat("[2019] Por indicador:\n"); print(table(dados_2019$indicador_id))
cat("[2019] Snapshot:\n"); print(head(dados_2019, 5))
saveRDS(dados_2019, file.path(DIR_TIDY, "_snap_2019_sm.rds"))

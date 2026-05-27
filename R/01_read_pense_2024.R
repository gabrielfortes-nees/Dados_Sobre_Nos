# 01_read_pense_2024.R
# Le as 8 tabelas de Saude Mental da PeNSE 2024 (Tema 12).
# Cada arquivo "Tabelas 12.X.xlsx" tem 6 sheets:
#   12.X.1        = Grandes Regioes (com subgrupos etarios)
#   12.X.2        = UFs
#   12.X.3        = Capitais
#   12.X.1 (CV)   = idem com coef. variacao
#   12.X.2 (CV)
#   12.X.3 (CV)

source(file.path("R", "00_setup.R"))

DIR_2024 <- path(DIR_BRUTOS, "pense_2024", "Tema_12_Saude_Mental_XLSX_20260525")

# Mapeia o numero do indicador (1..8) ao indicador_id padronizado
IND_2024 <- c(
  "12.1" = "sem_amigos",
  "12.2" = "preocupado",
  "12.3" = "triste",
  "12.4" = "ninguem_preocupava",
  "12.5" = "irritado",
  "12.6" = "vida_nao_vale",
  "12.7" = "autoaval_sm_negativa",
  "12.8" = "autolesao"
)

# Le uma "sheet de valores" da PeNSE 2024 (12.X.1 / .2 / .3)
# Retorna data.frame longo com colunas geo_nome, sexo, dep_admin, valor, ic_inf, ic_sup
ler_sheet_2024_valores <- function(arquivo, sheet) {
  # Le tudo como texto para evitar coercoes; pegamos numeros depois
  raw <- suppressMessages(read_excel(arquivo, sheet = sheet, col_names = FALSE,
                                     col_types = "text", .name_repair = "minimal"))
  raw <- as.data.frame(raw, stringsAsFactors = FALSE)

  # Layout: col1 = geografia, col2-16 = 5 blocos x 3 colunas (% / IC inf / IC sup)
  # Blocos na ordem: Total, Homem, Mulher, Publica, Privada
  blocos <- c("Total", "Homem", "Mulher", "Publica", "Privada")
  # Identifica a primeira linha de dados (depois dos cabecalhos)
  # Heuristica: primeira linha em que a col1 nao e vazia E col2 e numerica
  ncol_raw <- ncol(raw)
  if (ncol_raw < 16) {
    stop(sprintf("Sheet %s tem %d colunas; esperado >= 16", sheet, ncol_raw))
  }
  # Estrategia: localizar a linha que contem "Limite superior" (fim do cabecalho)
  # e tomar a partir dela + 1, pulando uma eventual linha em branco.
  contem_marcador_cabecalho <- function(linha_vec, padrao) {
    any(str_detect(replace_na(linha_vec, ""),
                   regex(padrao, ignore_case = TRUE)))
  }
  fim_cabecalho <- NA_integer_
  for (i in seq_len(nrow(raw))) {
    linha_vec <- as.character(unlist(raw[i, ]))
    if (contem_marcador_cabecalho(linha_vec, "Limite\\s+superior")) {
      fim_cabecalho <- i
      break
    }
  }
  if (is.na(fim_cabecalho)) stop(sprintf("Nao achei 'Limite superior' em %s", sheet))
  primeira_linha_dados <- fim_cabecalho + 1
  if (primeira_linha_dados > nrow(raw)) stop("Nada apos cabecalho em ", sheet)

  dados <- raw[primeira_linha_dados:nrow(raw), 1:16, drop = FALSE]
  colnames(dados) <- c(
    "geo_nome",
    "Total_v",     "Total_li",     "Total_ls",
    "Homem_v",     "Homem_li",     "Homem_ls",
    "Mulher_v",    "Mulher_li",    "Mulher_ls",
    "Publica_v",   "Publica_li",   "Publica_ls",
    "Privada_v",   "Privada_li",   "Privada_ls"
  )
  # Remove linhas vazias e linhas de fonte/nota
  dados <- dados %>%
    filter(!is.na(geo_nome), nzchar(str_squish(geo_nome))) %>%
    filter(!str_detect(geo_nome, regex("^Fonte|^Nota|^Estima", ignore_case = TRUE))) %>%
    # Em sheets .1 ha sublinhas tipo "13 a 17 anos", "13 a 15 anos", "16 a 17 anos"
    # antes de cada bloco. Esse marcador fica em geo_nome mas sem valores.
    mutate(across(-geo_nome, ~ suppressWarnings(as.numeric(.))))

  # Marca subgrupos etarios (so afeta sheets .1)
  dados <- dados %>%
    mutate(
      eh_marcador_idade = str_detect(geo_nome, regex("^\\s*(\\d{2})\\s*[ae]\\s*(\\d{2})\\s*anos\\s*$", TRUE)),
      grupo_idade_marcador = if_else(eh_marcador_idade, str_squish(geo_nome), NA_character_)
    ) %>%
    fill(grupo_idade_marcador, .direction = "down") %>%
    filter(!eh_marcador_idade) %>%
    select(-eh_marcador_idade) %>%
    # Filtra linhas que sao so 'cabecalho de bloco' (sem nenhum valor numerico)
    filter(!if_all(c(Total_v, Homem_v, Mulher_v), is.na))

  # Pivot pra formato longo: 5 blocos x (valor, ic_inf, ic_sup)
  long <- dados %>%
    pivot_longer(
      cols = -c(geo_nome, grupo_idade_marcador),
      names_to = c("bloco", ".value"),
      names_sep = "_"
    ) %>%
    rename(valor = v, ic_inf = li, ic_sup = ls) %>%
    mutate(
      sexo = case_when(
        bloco == "Total"  ~ "total",
        bloco == "Homem"  ~ "homem",
        bloco == "Mulher" ~ "mulher",
        TRUE              ~ "total"
      ),
      dep_admin = case_when(
        bloco == "Publica" ~ "publica",
        bloco == "Privada" ~ "privada",
        TRUE               ~ "total"
      )
    ) %>%
    select(geo_nome, grupo_idade_marcador, sexo, dep_admin, valor, ic_inf, ic_sup)

  long
}

ler_sheet_2024_cv <- function(arquivo, sheet) {
  raw <- suppressMessages(read_excel(arquivo, sheet = sheet, col_names = FALSE,
                                     col_types = "text", .name_repair = "minimal"))
  raw <- as.data.frame(raw, stringsAsFactors = FALSE)
  if (ncol(raw) < 11) return(tibble())
  # Cabecalho CV nao tem "Limite superior"; usa "CV" como marcador
  fim_cabecalho <- NA_integer_
  for (i in seq_len(nrow(raw))) {
    linha_vec <- as.character(unlist(raw[i, ]))
    has_cv <- any(str_detect(replace_na(linha_vec, ""), regex("^\\s*CV\\s*$", ignore_case = TRUE)))
    if (has_cv) { fim_cabecalho <- i; break }
  }
  if (is.na(fim_cabecalho)) return(tibble())
  i0 <- fim_cabecalho + 1
  if (i0 > nrow(raw)) return(tibble())
  dados <- raw[i0:nrow(raw), 1:11, drop = FALSE]
  colnames(dados) <- c("geo_nome",
                       "Total_v","Total_cv",
                       "Homem_v","Homem_cv",
                       "Mulher_v","Mulher_cv",
                       "Publica_v","Publica_cv",
                       "Privada_v","Privada_cv")
  dados <- dados %>%
    filter(!is.na(geo_nome), nzchar(str_squish(geo_nome))) %>%
    filter(!str_detect(geo_nome, regex("^Fonte|^Nota|^Estima", TRUE))) %>%
    mutate(across(-geo_nome, ~ suppressWarnings(as.numeric(.)))) %>%
    mutate(eh_marcador_idade = str_detect(geo_nome, regex("^\\s*(\\d{2})\\s*[ae]\\s*(\\d{2})\\s*anos\\s*$", TRUE)),
           grupo_idade_marcador = if_else(eh_marcador_idade, str_squish(geo_nome), NA_character_)) %>%
    fill(grupo_idade_marcador, .direction = "down") %>%
    filter(!eh_marcador_idade) %>%
    select(-eh_marcador_idade) %>%
    filter(!if_all(c(Total_v, Homem_v, Mulher_v), is.na))

  long <- dados %>%
    pivot_longer(cols = -c(geo_nome, grupo_idade_marcador),
                 names_to = c("bloco", ".value"), names_sep = "_") %>%
    rename(cv = cv) %>%  # ja se chama cv
    mutate(
      sexo = case_when(bloco=="Total"~"total", bloco=="Homem"~"homem", bloco=="Mulher"~"mulher", TRUE~"total"),
      dep_admin = case_when(bloco=="Publica"~"publica", bloco=="Privada"~"privada", TRUE~"total")
    ) %>%
    select(geo_nome, grupo_idade_marcador, sexo, dep_admin, cv)
  long
}

# Le um arquivo 2024 inteiro (6 sheets) e retorna data.frame tidy
ler_arquivo_2024 <- function(arquivo) {
  base_id <- str_extract(basename(arquivo), "12\\.\\d") # "12.1", "12.2", ...
  indicador_id <- IND_2024[[base_id]]
  if (is.null(indicador_id)) stop("Indicador desconhecido: ", base_id)

  sheets_valores <- paste0(base_id, c(".1", ".2", ".3"))
  sheets_cv      <- paste0(base_id, c(".1 (CV)", ".2 (CV)", ".3 (CV)"))
  niveis_geo     <- c("regiao", "uf", "capital")

  # KNOWN ISSUE: sheet 12.1.2 (sem_amigos / UFs) tem rotulos deslocados na
  # publicacao IBGE (Brasil recebe valor de Norte, Norte recebe valor de RO, etc).
  # Confirmado comparando com a sheet 12.1.1 (Brasil=4.48 vs 6.10 na .2).
  # As outras sheets X.X.2 estao corretas. Descartamos a 12.1.2 do dataset.
  pular_12_1_2 <- (base_id == "12.1")

  out <- list()
  for (k in seq_along(sheets_valores)) {
    if (pular_12_1_2 && niveis_geo[k] == "uf") {
      message("[2024] Pulando sheet 12.1.2 (bug IBGE: labels deslocados)")
      next
    }
    sh_v <- sheets_valores[k]
    sh_cv <- sheets_cv[k]
    nivel <- niveis_geo[k]

    df_v  <- ler_sheet_2024_valores(arquivo, sh_v) %>% mutate(geo_nivel_raw = nivel)
    df_cv <- ler_sheet_2024_cv(arquivo, sh_cv)
    if (nrow(df_cv) > 0) {
      df <- df_v %>%
        left_join(df_cv,
                  by = c("geo_nome","grupo_idade_marcador","sexo","dep_admin"),
                  relationship = "one-to-one")
    } else {
      df <- df_v %>% mutate(cv = NA_real_)
    }
    out[[k]] <- df
  }
  res <- bind_rows(out) %>%
    mutate(
      ano = 2024L,
      indicador_id = indicador_id,
      fonte_arquivo = basename(arquivo)
    )
  res
}

# Executa para os 8 arquivos
arquivos_2024 <- dir_ls(DIR_2024, glob = "*.xlsx") %>% as.character() %>% sort()
cat("[2024] Encontrados", length(arquivos_2024), "arquivos.\n")

dados_2024 <- map_dfr(arquivos_2024, function(arq) {
  cat("[2024] lendo:", basename(arq), "\n")
  ler_arquivo_2024(arq)
})

cat("[2024] Linhas tidy:", nrow(dados_2024), "\n")
cat("[2024] Indicadores:\n"); print(table(dados_2024$indicador_id))
cat("[2024] Niveis geo:\n"); print(table(dados_2024$geo_nivel_raw))
cat("[2024] Snapshot:\n"); print(head(dados_2024, 10))

# Salva snapshot para inspecao
saveRDS(dados_2024, file.path(DIR_TIDY, "_snap_2024_sm.rds"))
cat("[2024] Snapshot salvo em dados_tratados/_snap_2024_sm.rds\n")

# 12_microdados_idade_raca.R
# Reconstroi, a partir dos microdados da PeNSE 2024, os indicadores "simples" (percentual,
# categoria NA) das tabelas por UF (abas X.Y.2) e os desagrega por GRUPO DE IDADE (13-15 / 16-17)
# e COR/RACA (branca, preta, parda; amarela e indigena com alerta) em Alagoas e no Brasil.
#
# Regras:
#   - definicao de cada indicador (numerador/denominador) vem de dados_tratados/mapa_indicadores_microdados.csv
#   - desenho amostral oficial do IBGE (Exemplo_R.txt): conglomerado ESCOLA, estrato ESTRATO_EXP,
#     peso PESO_INICIAL, pos-estratificacao POSEST/TOTAIS_POSEST, dominio IND_EXPANSAO == 1
#   - universo das tabelas: escolares de 13 a 17 anos (IDADE_AGREG 2 ou 3)
#   - validacao: Brasil total e Alagoas total contra o valor publicado pelo IBGE;
#     "ok" se |dif| <= 0,5 p.p. (Brasil) E <= 1,0 p.p. (Alagoas). So indicadores "ok" sao desagregados.
#
# Saidas (dados_tratados/):
#   validacao_microdados.csv
#   pense2024_al_idade_raca.parquet / .csv  (aba, sub, grupo_tipo, grupo, geo, valor, ic_inf, ic_sup, cv, n, alerta)

source("R/00_setup.R")
suppressPackageStartupMessages({ library(data.table); library(survey) })
options(survey.lonely.psu = "adjust")

DIR_MICRO <- path(DIR_BRUTOS, "microdados", "pense_2024")
ARQ_CSV   <- path(DIR_MICRO, "CSV", "PENSE2024_MICRODADOS.csv")
TOL_BR <- 0.5; TOL_AL <- 1.0

# ---------------------------------------------------------------- mapa
mapa <- fread(path(DIR_TIDY, "mapa_indicadores_microdados.csv"), colClasses = list(character = "aba"))
mapa[is.na(numerador), numerador := ""]; mapa[is.na(denominador), denominador := ""]
mapa[, id := paste0("y_", gsub(".", "_", aba, fixed = TRUE), "_", sub)]

# ---------------------------------------------------------------- microdados (so colunas necessarias)
AUP_ITENS <- c("B02028","B02029","B02030A","B02031","B02032","B02033","B02034","B02035",
               "B02036","B02037","B02038A","B02039","B02040","B02048")
cab <- names(fread(ARQ_CSV, nrows = 0))
vars_mapa <- unique(unlist(regmatches(c(mapa$numerador, mapa$denominador),
                                      gregexpr("[A-Z][A-Z0-9_]+", c(mapa$numerador, mapa$denominador)))))
DESENHO <- c("ESCOLA","ESTRATO_EXP","PESO_INICIAL","POSEST","TOTAIS_POSEST","IND_EXPANSAO","UF",
             "IDADE_AGREG","B01001A","B01002","DEP_ADMIN")
sel <- intersect(cab, unique(c(DESENHO, AUP_ITENS, vars_mapa)))
pense <- fread(ARQ_CSV, select = sel)
message("microdados: ", nrow(pense), " linhas, ", ncol(pense), " colunas lidas")

# variaveis derivadas usadas no mapa
m_aup <- as.matrix(pense[, ..AUP_ITENS])
pense[, AUP := rowSums(m_aup == 1)]
pense[, AUP_RESP := rowSums(m_aup > 0) > 0]
rm(m_aup)

# indicadores 0/1 (NA fora do denominador)
for (i in which(mapa$disponivel)) {
  den <- pense[, eval(parse(text = mapa$denominador[i]))] %in% TRUE
  num <- pense[, eval(parse(text = mapa$numerador[i]))] %in% TRUE
  set(pense, j = mapa$id[i], value = ifelse(den, as.numeric(num), NA_real_))
}

# grupos
pense[, `:=`(
  AL     = factor(ifelse(UF == 27, "Alagoas", "outras"), c("Alagoas", "outras")),
  SEXO   = factor(B01001A, 1:2, c("homem", "mulher")),
  IDADE_G = factor(IDADE_AGREG, 2:3, c("13-15", "16-17")),
  RACA   = factor(B01002, 1:5, c("branca", "preta", "amarela", "parda", "indigena"))
)]

# ---------------------------------------------------------------- desenho (uma vez)
pop_posest <- unique(pense[, .(POSEST, Freq = TOTAIS_POSEST)])
desenho_pre <- svydesign(ids = ~ESCOLA, strata = ~ESTRATO_EXP, weights = ~PESO_INICIAL,
                         nest = TRUE, data = as.data.frame(pense))
desenho <- postStratify(desenho_pre, strata = ~POSEST, population = as.data.frame(pop_posest))
validos <- subset(desenho, IND_EXPANSAO == 1)
d1317   <- subset(validos, IDADE_AGREG %in% 2:3)
rm(desenho_pre, desenho); rm(pense); invisible(gc())

tot_br <- coef(svytotal(~I(IDADE_AGREG %in% 2:3), validos))[2]
tot_al <- coef(svytotal(~I(IDADE_AGREG %in% 2:3 & UF == 27), validos))[2]
message(sprintf("checagem 1.1.2 (13-17 anos): Brasil %.0f | Alagoas %.0f", tot_br, tot_al))

# ---------------------------------------------------------------- funcoes de estimacao
# designs pos-estratificados mantem as linhas fora do subconjunto com prob = Inf
no_dominio <- function(dk, y) is.finite(dk$prob) & !is.na(dk$variables[[y]])
fmt <- function(est, se, n, ci) {
  data.table(valor = 100 * unname(est), ic_inf = 100 * unname(ci[, 1]), ic_sup = 100 * unname(ci[, 2]),
             cv = 100 * as.numeric(se) / as.numeric(est), n = n)
}
est_total <- function(dk, y) {
  m <- svymean(as.formula(paste0("~", y)), dk, na.rm = TRUE)
  cbind(grupo = "total", fmt(coef(m), SE(m), sum(no_dominio(dk, y)), confint(m)))
}
est_by <- function(dk, y, by) {
  f <- as.formula(paste0("~", y)); b <- as.formula(paste0("~", paste(by, collapse = "+")))
  r <- svyby(f, b, dk, svymean, keep.var = TRUE, drop.empty.groups = TRUE, na.rm = TRUE)
  n <- as.data.table(dk$variables)[no_dominio(dk, y), .N, by = by]
  key <- do.call(paste, c(lapply(by, function(v) as.character(r[[v]])), sep = "|"))
  nkey <- do.call(paste, c(lapply(by, function(v) as.character(n[[v]])), sep = "|"))
  out <- fmt(coef(r), SE(r), n$N[match(key, nkey)], confint(r))
  cbind(as.data.table(r[, by, drop = FALSE]), out)
}

# ---------------------------------------------------------------- valores publicados
pub <- as.data.table(read_parquet(path(DIR_TIDY, "pense2024_uf_todos_temas.parquet")))[
  is.na(categoria) & segmento %in% c("total", "homem", "mulher")]
# abas com varios indicadores sem categoria (19.7.2, 19.8.2, 19.13.2): sub = ordem do valor
pub[, sub := match(valor, unique(valor)), by = .(aba, nivel, nome, segmento)]
pub <- unique(pub[, .(aba, sub, nivel, nome, segmento, valor)])
get_pub <- function(a, s, nm, sg) { x <- pub[aba == a & sub == s & nome == nm & segmento == sg]$valor; if (length(x)) x[1] else NA_real_ }

# Bug IBGE: nas abas 12.1.2 e 13.9.2 (linha sem categoria) os valores estao deslocados uma linha
# para cima em relacao aos rotulos (o rotulo "Brasil" traz o valor do Norte etc.). Para a validacao,
# Alagoas = linha rotulada "Pernambuco" (a imediatamente anterior) e Brasil = tabela X.Y.1 (sem o bug).
DESLOCADAS <- c("12.1.2", "13.9.2")
brasil_x1 <- function(a) {
  tema <- strsplit(a, ".", fixed = TRUE)[[1]]
  arq <- dir_ls(DIR_BRUTOS / "pense_2024", recurse = TRUE, regexp = sprintf("Tabelas %s\\.%s\\.xlsx$", tema[1], tema[2]))[1]
  x <- suppressMessages(read_excel(arq, sheet = sprintf("%s.%s.1", tema[1], tema[2]), col_names = FALSE, col_types = "text"))
  as.numeric(x[[2]][which(str_squish(x[[1]]) == "Brasil")[1]])
}

# ---------------------------------------------------------------- 1) validacao
val <- rbindlist(lapply(seq_len(nrow(mapa)), function(i) {
  m <- mapa[i]
  bp <- get_pub(m$aba, m$sub, "Brasil", "total"); ap <- get_pub(m$aba, m$sub, "Alagoas", "total")
  hp <- get_pub(m$aba, m$sub, "Alagoas", "homem"); mp <- get_pub(m$aba, m$sub, "Alagoas", "mulher")
  nota <- m$notas
  if (m$aba %in% DESLOCADAS) {
    bp <- brasil_x1(m$aba); ap <- get_pub(m$aba, m$sub, "Pernambuco", "total"); hp <- mp <- NA_real_
  }
  base <- data.table(aba = m$aba, sub = m$sub, brasil_pub = bp, al_pub = ap, al_homem_pub = hp, al_mulher_pub = mp)
  if (!m$disponivel) return(cbind(base, brasil_micro = NA_real_, al_micro = NA_real_,
                                  al_homem_micro = NA_real_, al_mulher_micro = NA_real_, note = nota))
  dk <- d1317[!is.na(d1317$variables[[m$id]]), ]
  br <- est_total(dk, m$id)$valor
  al <- est_by(dk, m$id, "AL")[AL == "Alagoas"]$valor
  sx <- est_by(dk, m$id, c("SEXO", "AL"))[AL == "Alagoas"]
  cbind(base, brasil_micro = br, al_micro = al,
        al_homem_micro = sx[SEXO == "homem"]$valor[1], al_mulher_micro = sx[SEXO == "mulher"]$valor[1], note = nota)
}), fill = TRUE)
val[, `:=`(dif_brasil = brasil_micro - brasil_pub, dif_al = al_micro - al_pub)]
val[, status := fifelse(!is.na(dif_brasil) & !is.na(dif_al) & abs(dif_brasil) <= TOL_BR & abs(dif_al) <= TOL_AL, "ok", "falhou")]
val[is.na(brasil_micro), note := paste0("nao reconstruido: ", note)]
setcolorder(val, c("aba", "sub", "brasil_pub", "brasil_micro", "al_pub", "al_micro", "status", "note",
                   "dif_brasil", "dif_al", "al_homem_pub", "al_homem_micro", "al_mulher_pub", "al_mulher_micro"))
num_cols <- names(val)[sapply(val, is.numeric) & names(val) != "sub"]
val[, (num_cols) := lapply(.SD, round, 3), .SDcols = num_cols]
fwrite(val, path(DIR_TIDY, "validacao_microdados.csv"))
message(sprintf("validacao: %d ok / %d linhas (%d abas ok de %d)", sum(val$status == "ok"), nrow(val),
                uniqueN(val[status == "ok"]$aba), uniqueN(val$aba)))

# ---------------------------------------------------------------- 2) desagregacao (so status ok)
ok <- merge(mapa, val[status == "ok", .(aba, sub)], by = c("aba", "sub"))
res <- rbindlist(lapply(seq_len(nrow(ok)), function(i) {
  m <- ok[i]
  dk <- d1317[!is.na(d1317$variables[[m$id]]), ]
  out <- list()
  for (g in c("IDADE_G", "RACA")) {
    tipo <- if (g == "IDADE_G") "idade" else "raca"
    br <- est_by(dk, m$id, g); setnames(br, g, "grupo")
    al <- est_by(dk, m$id, c(g, "AL"))[AL == "Alagoas"][, AL := NULL]; setnames(al, g, "grupo")
    out[[length(out) + 1]] <- cbind(grupo_tipo = tipo, geo = "Brasil", br)
    out[[length(out) + 1]] <- cbind(grupo_tipo = tipo, geo = "Alagoas", al)
  }
  cbind(aba = m$aba, sub = m$sub, rbindlist(out, use.names = TRUE))
}))
res[, grupo := as.character(grupo)]
res[valor == 0, cv := NA_real_]
res[, alerta := fifelse(grupo %in% c("amarela", "indigena"), "amarela/indigena: amostra pequena, nao publicar sem cautela", "")]
res[n < 50, alerta := trimws(paste(alerta, "n<50"))]
res[!is.na(cv) & cv > 30, alerta := trimws(paste(alerta, "CV>30%"))]
ord_g <- c("13-15", "16-17", "branca", "preta", "parda", "amarela", "indigena")
res[, ord := match(grupo, ord_g)]
setorder(res, aba, sub, geo, grupo_tipo, ord); res[, ord := NULL]
setcolorder(res, c("aba", "sub", "grupo_tipo", "grupo", "geo", "valor", "ic_inf", "ic_sup", "cv", "n", "alerta"))
write_parquet(res, path(DIR_TIDY, "pense2024_al_idade_raca.parquet"))
fwrite(res, path(DIR_TIDY, "pense2024_al_idade_raca.csv"))
message("desagregacao: ", nrow(res), " linhas, ", uniqueN(res[, .(aba, sub)]), " indicadores")

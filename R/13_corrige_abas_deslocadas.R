# 13_corrige_abas_deslocadas.R
# Nas abas 12.1.2 (sem amigos proximos) e 13.9.2 (nao vacinados contra HPV, linha geral) da PeNSE 2024
# os valores do IBGE estao desalinhados dos rotulos de UF. Aqui recalculamos essas duas linhas a partir
# dos microdados (desenho oficial IBGE), para Brasil, regioes e as 27 UFs, por sexo e rede, usando
# a definicao validada em mapa_indicadores_microdados.csv (bate com o IBGE em Brasil e Alagoas).
# Saida: dados_tratados/pense2024_correcoes_microdados.parquet (aplicada pelo R/11).

source("R/00_setup.R")
suppressMessages({ library(survey); library(data.table) })
options(survey.lonely.psu = "adjust")

ABAS <- c("12.1.2", "13.9.2")
ARQ_CSV <- path(DIR_BRUTOS, "microdados", "pense_2024", "CSV", "PENSE2024_MICRODADOS.csv")
mapa <- fread(path(DIR_TIDY, "mapa_indicadores_microdados.csv"), colClasses = list(character = "aba"))[aba %in% ABAS & sub == 1]

vars <- unique(unlist(regmatches(c(mapa$numerador, mapa$denominador),
                                 gregexpr("[A-Z][A-Z0-9_]+", c(mapa$numerador, mapa$denominador)))))
pense <- fread(ARQ_CSV, select = unique(c("ESCOLA","ESTRATO_EXP","PESO_INICIAL","POSEST","TOTAIS_POSEST",
                                          "IND_EXPANSAO","UF","REGIAO","IDADE_AGREG","B01001A","DEP_ADMIN", vars)))
for (i in seq_len(nrow(mapa))) {
  den <- pense[, eval(parse(text = mapa$denominador[i]))] %in% TRUE
  num <- pense[, eval(parse(text = mapa$numerador[i]))] %in% TRUE
  set(pense, j = paste0("y", i), value = ifelse(den, as.numeric(num), NA_real_))
}
pense[, `:=`(SEXO = factor(B01001A, 1:2, c("homem", "mulher")),
             REDE = factor(DEP_ADMIN, 1:2, c("publica", "privada")),
             REG  = factor(REGIAO, 1:5, c("Norte", "Nordeste", "Sudeste", "Sul", "Centro-Oeste")),
             TODOS = factor("total"))]

pop_posest <- unique(pense[, .(POSEST, Freq = TOTAIS_POSEST)])
des <- postStratify(svydesign(ids = ~ESCOLA, strata = ~ESTRATO_EXP, weights = ~PESO_INICIAL, nest = TRUE,
                              data = as.data.frame(pense)),
                    strata = ~POSEST, population = as.data.frame(pop_posest))
d1317 <- subset(des, IND_EXPANSAO == 1 & IDADE_AGREG %in% 2:3)

NOME_UF <- c("11"="Rondonia","12"="Acre","13"="Amazonas","14"="Roraima","15"="Para","16"="Amapa","17"="Tocantins",
  "21"="Maranhao","22"="Piaui","23"="Ceara","24"="Rio Grande do Norte","25"="Paraiba","26"="Pernambuco","27"="Alagoas",
  "28"="Sergipe","29"="Bahia","31"="Minas Gerais","32"="Espirito Santo","33"="Rio de Janeiro","35"="Sao Paulo",
  "41"="Parana","42"="Santa Catarina","43"="Rio Grande do Sul","50"="Mato Grosso do Sul","51"="Mato Grosso",
  "52"="Goias","53"="Distrito Federal")

estima <- function(y, geo, seg) {
  r <- svyby(as.formula(paste0("~", y)), as.formula(paste0("~", geo, "+", seg)), d1317, svymean,
             na.rm = TRUE, drop.empty.groups = TRUE)
  ci <- confint(r)
  data.table(geo_val = as.character(r[[geo]]), segmento = as.character(r[[seg]]),
             valor = 100 * coef(r), ic_inf = 100 * ci[, 1], ic_sup = 100 * ci[, 2],
             cv = 100 * SE(r) / coef(r))
}

res <- rbindlist(lapply(seq_len(nrow(mapa)), function(i) {
  y <- paste0("y", i)
  rbindlist(lapply(c("TODOS", "SEXO", "REDE"), function(seg) rbindlist(list(
    estima(y, "UF", seg)[, `:=`(nivel = "uf", codigo = geo_val, nome = NOME_UF[geo_val])],
    estima(y, "REG", seg)[, `:=`(nivel = "regiao", codigo = geo_val, nome = geo_val)],
    estima(y, "TODOS", seg)[, `:=`(nivel = "brasil", codigo = "BR", nome = "Brasil")]
  ))))[, aba := mapa$aba[i]]
}))
res[, geo_val := NULL]

# Checagem contra os valores do IBGE que nao sofrem o bug (Brasil na X.Y.1)
cat("[13] Brasil total:\n"); print(res[nivel == "brasil" & segmento == "total", .(aba, valor)])
cat("[13] Alagoas total:\n"); print(res[nome == "Alagoas" & segmento == "total", .(aba, valor)])
write_parquet(res, path(DIR_TIDY, "pense2024_correcoes_microdados.parquet"))
cat("[13] linhas:", nrow(res), "\n")

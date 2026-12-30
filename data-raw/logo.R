# Hexágono de fhirbuild, de la misma familia que el de fhirviews.
# Rscript data-raw/logo.R genera man/figures/logo.png (necesita la fuente Inter).

library(grid)

fondo  <- "#B4480F"
dorado <- "#FDBF2D"
blanco <- "#FFFFFF"

llaves <- function(x, y, ancho = 122, alto = 260) {
  # Dos llaves dibujadas con curvas, para no depender de una fuente.
  for (s in c(-1, 1)) {
    a <- ancho / 2; h <- alto / 2
    curva <- rbind(c(a - 34, h), c(a, h), c(a, h - 12), c(a, h - 44), c(a, 44),
                   c(a, 14), c(a + 12, 0), c(a + 40, 0), c(a + 12, 0),
                   c(a, -14), c(a, -44), c(a, -(h - 44)), c(a, -(h - 12)),
                   c(a, -h), c(a - 34, -h))
    grid.xspline(x + s * curva[, 1], y + curva[, 2], shape = c(0, rep(0.6, 6), 0, rep(0.6, 6), 0),
                 default.units = "native",
                 gp = gpar(col = blanco, lwd = 34 * escala, lineend = "butt", linejoin = "round"))
  }
}
flecha <- function(x, y, largo = 118) {
  a <- largo / 2
  grid.polygon(x + c(-a, 4, 4, a, 4, 4, -a), y + c(17, 17, 52, 0, -52, -17, -17),
               default.units = "native", gp = gpar(fill = blanco, col = NA))
}
caja <- function(x, y, w, h, color = blanco) {
  grid.rect(x, y, w, h, default.units = "native", gp = gpar(fill = color, col = NA))
}
tabla <- function(x, y, w = 270, h = 250, filas = 3, sep = 14) {
  aw <- (w - sep) / 2; ah <- (h - sep * (filas - 1)) / filas
  for (i in seq_len(filas)) for (j in 1:2) {
    caja(x - w / 2 + aw / 2 + (j - 1) * (aw + sep), y + h / 2 - ah / 2 - (i - 1) * (ah + sep),
         aw, ah, if (i == 1) dorado else blanco)
  }
}

dir.create("man/figures", showWarnings = FALSE, recursive = TRUE)
png("man/figures/logo.png", width = 1040, height = 1200, bg = "transparent", type = "cairo")
escala <- 96 / 72  # lwd 1 = 1/96 de pulgada; el dispositivo va a 72 ppp
grid.newpage()
pushViewport(viewport(xscale = c(0, 1040), yscale = c(0, 1200)))
ang <- pi / 2 + (0:5) * pi / 3
grid.polygon(520 + 596 * cos(ang), 600 + 596 * sin(ang), default.units = "native", gp = gpar(fill = dorado, col = NA))
grid.polygon(520 + 566 * cos(ang), 600 + 566 * sin(ang), default.units = "native", gp = gpar(fill = fondo, col = NA))

# Ícono: de una tabla a un recurso FHIR
tabla(265, 760)
flecha(490, 760)
llaves(745, 760, ancho = 170)
caja(745, 760, 74, 74, dorado)

grid.text("fhirbuild", 520, 455, default.units = "native",
          gp = gpar(col = blanco, fontfamily = "Inter", fontface = "bold", fontsize = 178))
grid.text("Tables to FHIR in R", 520, 318, default.units = "native",
          gp = gpar(col = blanco, fontfamily = "Inter", fontface = "bold", fontsize = 60))
invisible(dev.off())

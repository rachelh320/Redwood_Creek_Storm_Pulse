# ============================================================
# Phase 0: Install initial R packages
# Redwood Creek Hydrograph Project
# ============================================================

initial_packages <- c(
  "readr",
  "dplyr",
  "lubridate",
  "ggplot2",
  "sf"
)

missing_packages <- initial_packages[
  !vapply(
    initial_packages,
    requireNamespace,
    logical(1),
    quietly = TRUE
  )
]

if (length(missing_packages) > 0) {
  install.packages(missing_packages)
}

lapply(
  initial_packages,
  library,
  character.only = TRUE
)

message("All initial packages are installed and loaded.")
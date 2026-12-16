# ============================================================
# Phase 2: Clean and standardize tabular data
# Redwood Creek Hydrograph Project
# ============================================================

library(readr)
library(dplyr)
library(lubridate)

# Create processed-data folder if needed
dir.create(
  "data/processed",
  showWarnings = FALSE,
  recursive = TRUE
)

# ------------------------------------------------------------
# 1. Read raw precipitation data
# ------------------------------------------------------------

precip_raw <- read_csv(
  "data/raw/precip/RWC_hourly_precip_NOAA.csv",
  col_types = cols(
    station = col_character(),
    Date = col_character(),
    precip_in = col_double()
  )
)

precip_clean <- precip_raw %>%
  mutate(
    Date_raw = Date,
    Date = mdy_hm(
      Date_raw,
      tz = "America/Los_Angeles",
      quiet = TRUE
    )
  ) %>%
  select(
    station,
    Date,
    Date_raw,
    precip_in
  ) %>%
  arrange(Date)

# ------------------------------------------------------------
# 2. Read raw discharge data
# ------------------------------------------------------------

discharge_raw <- read_csv(
  "data/raw/discharge/RW_Creek_Continous_Discharge.csv",
  col_types = cols(
    Date = col_character(),
    unit_of_measure = col_character(),
    Discharge_cfs = col_double()
  )
)

discharge_clean <- discharge_raw %>%
  mutate(
    Date_raw = Date,
    Date = ymd_hms(
      Date_raw,
      tz = "America/Los_Angeles",
      quiet = TRUE
    )
  ) %>%
  select(
    Date,
    Date_raw,
    unit_of_measure,
    Discharge_cfs
  ) %>%
  arrange(Date)

# ------------------------------------------------------------
# 3. Save processed datasets
# ------------------------------------------------------------

write_csv(
  precip_clean,
  "data/processed/Redwood_Creek_Precipitation_Clean.csv",
  na = ""
)

write_csv(
  discharge_clean,
  "data/processed/Redwood_Creek_Discharge_Clean.csv",
  na = ""
)

# ------------------------------------------------------------
# 4. Print quality checks
# ------------------------------------------------------------

cat("\nPrecipitation records:", nrow(precip_clean), "\n")
cat(
  "Unparsed precipitation dates:",
  sum(is.na(precip_clean$Date)),
  "\n"
)
cat(
  "Missing precipitation values:",
  sum(is.na(precip_clean$precip_in)),
  "\n"
)

cat("\nDischarge records:", nrow(discharge_clean), "\n")
cat(
  "Unparsed discharge dates:",
  sum(is.na(discharge_clean$Date)),
  "\n"
)
cat(
  "Missing discharge values:",
  sum(is.na(discharge_clean$Discharge_cfs)),
  "\n"
)

cat("\nProcessed files created:\n")
print(
  list.files(
    "data/processed",
    full.names = TRUE
  )
)
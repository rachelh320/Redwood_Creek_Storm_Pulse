# ============================================================
# Phase 1: Inventory and inspect project data
# Redwood Creek Hydrograph Project
# ============================================================

library(readr)
library(dplyr)
library(lubridate)
library(sf)

# Confirm the project working directory
project_directory <- getwd()
print(project_directory)

# List all files in the project
all_project_files <- list.files(
  recursive = TRUE,
  full.names = TRUE
)

print(all_project_files)

# List raw data files
raw_files <- list.files(
  "data/raw",
  recursive = TRUE,
  full.names = TRUE
)

cat("\nRaw data files:\n")
print(raw_files)

# Identify CSV files
csv_files <- raw_files[
  grepl("\\.csv$", raw_files, ignore.case = TRUE)
]

cat("\nCSV files found:\n")
print(csv_files)

# Inspect each CSV file
for (file in csv_files) {
  
  cat("\n----------------------------------------\n")
  cat("Inspecting:", file, "\n")
  cat("----------------------------------------\n")
  
  data_preview <- read_csv(
    file,
    n_max = 5,
    show_col_types = FALSE
  )
  
  cat("Column names:\n")
  print(names(data_preview))
  
  cat("\nPreview:\n")
  print(data_preview)
}

# List possible spatial files
network_files <- list.files(
  "network",
  recursive = TRUE,
  full.names = TRUE
)

cat("\nSpatial/network files:\n")
print(network_files)

library(readr)
library(dplyr)

csv_files <- list.files(
  "data/raw",
  pattern = "\\.csv$",
  recursive = TRUE,
  full.names = TRUE
)

for (file in csv_files) {
  
  data_check <- read_csv(
    file,
    show_col_types = FALSE
  )
  
  cat("\n========================================\n")
  cat("FILE:", file, "\n")
  cat("========================================\n")
  
  print(names(data_check))
  print(dim(data_check))
  print(summary(data_check))
  print(colSums(is.na(data_check)))
}

library(readr)
library(dplyr)
library(lubridate)

precip_file <- "data/raw/precip/RWC_hourly_precip_NOAA.csv"

precip <- read_csv(
  precip_file,
  show_col_types = FALSE
) %>%
  mutate(
    Date_parsed = mdy_hm(
      Date,
      tz = "America/Los_Angeles"
    )
  )

cat("Precipitation date range:\n")
print(range(precip$Date_parsed, na.rm = TRUE))

cat("\nUnrecognized dates:\n")
print(sum(is.na(precip$Date_parsed)))

cat("\nMissing precipitation rows:\n")
print(
  precip %>%
    filter(is.na(precip_in)) %>%
    select(Date, Date_parsed, precip_in) %>%
    head(20)
)

cat("\nDuplicate date-time records:\n")
print(
  precip %>%
    count(Date_parsed) %>%
    filter(n > 1)
)

cat("\nMost common time intervals:\n")

precip_intervals <- precip %>%
  arrange(Date_parsed) %>%
  mutate(
    interval_minutes = as.numeric(
      difftime(
        lead(Date_parsed),
        Date_parsed,
        units = "mins"
      )
    )
  ) %>%
  count(
    interval_minutes,
    sort = TRUE
  )

print(head(precip_intervals, 10))

cat("\nUnparsed precipitation dates:\n")

precip %>%
  filter(is.na(Date_parsed)) %>%
  select(Date, precip_in) %>%
  print(n = 25)

storm_start <- as.POSIXct(
  "2022-12-24 18:00:00",
  tz = "America/Los_Angeles"
)

storm_end <- as.POSIXct(
  "2022-12-31 18:00:00",
  tz = "America/Los_Angeles"
)

cat("\nMissing precipitation values during assigned storm:\n")

precip %>%
  filter(
    Date_parsed >= storm_start,
    Date_parsed <= storm_end,
    is.na(precip_in)
  ) %>%
  select(Date, Date_parsed, precip_in) %>%
  print(n = 50)

cat("\nNumber of precipitation records during assigned storm:\n")

precip %>%
  filter(
    Date_parsed >= storm_start,
    Date_parsed <= storm_end
  ) %>%
  summarise(
    records = n(),
    missing_precipitation = sum(is.na(precip_in))
  ) %>%
  print()
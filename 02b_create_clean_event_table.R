# ============================================================
# Create clean Redwood Creek storm event table
# ============================================================

library(readr)
library(dplyr)
library(lubridate)

storm_start <- as.POSIXct(
  "2022-12-24 17:00:00",
  tz = "America/Los_Angeles"
)

storm_end <- as.POSIXct(
  "2022-12-31 18:00:00",
  tz = "America/Los_Angeles"
)

precip_clean <- read_csv(
  "data/processed/Redwood_Creek_Precipitation_Clean.csv",
  show_col_types = FALSE
) %>%
  mutate(
    Date = with_tz(
      Date,
      tzone = "America/Los_Angeles"
    )
  )

discharge_clean <- read_csv(
  "data/processed/Redwood_Creek_Discharge_Clean.csv",
  show_col_types = FALSE
) %>%
  mutate(
    Date = with_tz(
      Date,
      tzone = "America/Los_Angeles"
    )
  )

storm_precip <- precip_clean %>%
  filter(
    Date >= storm_start,
    Date <= storm_end
  ) %>%
  transmute(
    hour = floor_date(Date, unit = "hour"),
    precip_mm = precip_in * 25.4
  )

storm_event_table <- discharge_clean %>%
  filter(
    Date >= storm_start,
    Date <= storm_end
  ) %>%
  transmute(
    time = Date,
    hour = floor_date(Date, unit = "hour"),
    discharge_m3s = Discharge_cfs * 0.028316846592
  ) %>%
  left_join(
    storm_precip,
    by = "hour"
  ) %>%
  select(
    time,
    precip_mm,
    discharge_m3s
  ) %>%
  arrange(time)

storm_event_table_csv <- storm_event_table %>%
  mutate(
    time = format(
      time,
      format = "%Y-%m-%d %H:%M:%S",
      tz = "America/Los_Angeles"
    )
  )

write_csv(
  storm_event_table_csv,
  "data/processed/Redwood_Creek_Clean_Event_Table.csv",
  na = ""
)

cat("\nClean event table created.\n")
cat("Records:", nrow(storm_event_table_csv), "\n")
cat(
  "Missing precipitation assignments:",
  sum(is.na(storm_event_table_csv$precip_mm)),
  "\n"
)
cat(
  "Missing discharge values:",
  sum(is.na(storm_event_table_csv$discharge_m3s)),
  "\n"
)

print(head(storm_event_table_csv, 10))
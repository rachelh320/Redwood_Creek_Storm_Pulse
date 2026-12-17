# Redwood Creek Storm Pulse Project

## Project description

This project presents a reproducible GIS and hydrological analysis of the December 2022 storm event in the Redwood Creek watershed, Humboldt County, California.

The rendered Quarto report and storm-pulse animation are hosted with GitHub Pages.

## Published report

View the complete report here:

https://rachelh320.github.io/Redwood_Creek_Storm_Pulse/

## Archived release

The v1.0.0 release is archived on Zenodo:

[![DOI](https://zenodo.org/badge/github/1498594905.svg)](https://doi.org/10.5281/zenodo.25312959)


## Reproducing the analysis

The analysis was created using RStudio, Quarto, and ArcGIS Pro.

1. Open the project in RStudio using:

   `Redwood Creek Final Project.Rproj`

2. Confirm that the required R packages are installed.

3. Run the R scripts in numerical order:

   - `00_setup_packages.R`
   - `01_inventory_and_inspect_data.R`
   - `02_clean_and_standardize_data.R`
   - `02b_create_clean_event_table.R`
   - `04_calculate_effective_precipitation.R`
   - `05_propogate_effective_precipitation.R`
   - `05a_inspect_geopckg_fields.R`
   - `06_create_three_panel_animation_final.R`

4. Open `index.qmd` in RStudio.

5. Click **Render** to create the web-facing `index.html` report.

6. Confirm that the rendered report displays the figures and animation locally.

7. Upload the updated `index.html` and any changed supporting files to GitHub.

GitHub Pages does not run the R code or render the Quarto document. The report must be rendered locally in RStudio before the updated HTML file is uploaded.

## Repository structure

The current repository uses a mostly flat structure for the analysis files.

### Rendered report files

- `index.html` ??? rendered Quarto report
- `index.qmd` ??? Quarto source document
- `index_files/figure-html/` ??? static figures used by the report
- `outputs/Redwood_Creek_Three_Panel_Animation.mp4` ??? embedded storm animation
- CSS and JavaScript files in the repository root ??? supporting Quarto files

### Analysis scripts

The R scripts are currently located in the repository root:

- `00_setup_packages.R`
- `01_inventory_and_inspect_data.R`
- `02_clean_and_standardize_data.R`
- `02b_create_clean_event_table.R`
- `04_calculate_effective_precipitation.R`
- `05_propogate_effective_precipitation.R`
- `05a_inspect_geopckg_fields.R`
- `06_create_three_panel_animation_final.R`

### Data and GIS files

The processed data and GIS files are also currently located in the repository root:

- `Redwood_Creek_Clean_Event_Table.csv`
- `Redwood_Creek_Precipitation_Clean.csv`
- `event_with_effective_precipitation.csv`
- `reach_travel_time_attributes.csv`
- `Gage_and_watershed_boundary.gpkg`
- `Output_Streams_Final_Project.gpkg`

The complete reach-level effective-precipitation table and cleaned continuous discharge table are retained locally because they are too large for convenient browser upload. The R scripts used to recreate the analysis are included in the repository.

## Main methods

- Precipitation was converted from inches to millimeters using `precip_mm = precip_in ?? 25.4`.
- Discharge was converted from cubic feet per second to cubic meters per second using `discharge_m3s = Discharge_cfs ?? 0.028316846592`.
- Fifteen-minute discharge observations were retained.
- Hourly precipitation values were assigned to each corresponding 15-minute discharge observation.
- Effective precipitation was calculated using a runoff coefficient of 0.578.
- Network travel time was estimated from reach length using an assumed average velocity of 1.0 m/s.
- The effective travel-time coefficient was `alpha = 0.00027778 hr/m`.
- The storm pulse was displayed using cumulative network travel time.

## Required software and R packages

Software:

- RStudio
- Quarto
- ArcGIS Pro

Main R packages:

- `sf`
- `dplyr`
- `readr`
- `lubridate`
- `ggplot2`
- `patchwork`
- `scales`
- `av`
- `ggspatial`
- `igraph`
- `knitr`

Packages can be installed with:

`install.packages(c("sf", "dplyr", "readr", "lubridate", "ggplot2", "patchwork", "scales", "av", "ggspatial", "igraph", "knitr"))`

## Limitations

- The routing model uses an assumed average stream velocity of 1.0 m/s.
- Travel time is estimated from reach length and does not represent measured hydraulic velocity.
- Reach-scale discharge and hydraulic flow were not modeled.
- A single basin-wide effective-precipitation signal was used instead of spatially varying rainfall inputs.
- Effective precipitation is calculated from observed precipitation and the runoff coefficient; it is not a separate observed dataset.
- The animation represents conceptual lagged pulse arrival through the synthetic network.
- The animation uses hourly precipitation values while preserving the observed 15-minute discharge readings.
- The quality of the modeled network depends on the GIS data, reach connectivity, elevation data, and processing decisions.

# Redwood Creek Storm Pulse Project

## Reproducing the analysis

This project was created using RStudio, Quarto, and ArcGIS Pro.

1. Open the project folder in RStudio:

   `Redwood Creek Final Project/`

2. Confirm that the required folders and files are present:

   - `data/raw/`
   - `data/processed/`
   - `network/synthetic_stream_network/`
   - `network/watershed_boundary/`
   - `scripts/`
   - `outputs/`

3. Confirm that the processed event table is located at:

   `data/processed/Redwood_Creek_Clean_Event_Table.csv`

4. Confirm that the synthetic stream network is located at:

   `network/synthetic_stream_network/Output_Streams_Final_Project.gpkg`

5. Confirm that the watershed boundary is located at:

   `network/watershed_boundary/Gage_and_watershed_boundary.gpkg`

6. Open the required R scripts in the `scripts/` folder and run them in sequence to recreate the processed data, effective precipitation, reach-level routing table, animation frames, and animation.

7. Open `index.qmd` in RStudio.

8. Click **Render** in the RStudio toolbar.

9. Quarto will create `index.html`.

10. Open `index.html` in a web browser to view the report.

11. Keep the animation file in the `outputs` folder so it can play inside the rendered HTML report:

    `outputs/Redwood_Creek_Three_Panel_Animation.mp4`

## Required software and packages

The project requires:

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
- `knitr`

Missing R packages can be installed using:

```r
install.packages(c(
  "sf",
  "dplyr",
  "readr",
  "lubridate",
  "ggplot2",
  "patchwork",
  "scales",
  "av",
  "ggspatial",
  "knitr"
))
```

## Limitations
- The routing model uses an assumed average stream velocity of 1.0 m/s and an effective travel-time coefficient of 0.00027778 hr/m.
- Travel time is estimated from reach length and does not represent measured hydraulic velocity.
- The model does not calculate reach-scale discharge or hydraulic flow.
- A single basin-wide effective-precipitation signal is used instead of spatially varying rainfall inputs for individual subbasins.
- Effective precipitation is calculated from the runoff coefficient and observed precipitation; it is not a separate observed precipitation dataset.
- The animation shows modeled pulse arrival through the synthetic network and should not be interpreted as a calibrated hydraulic simulation.
- The animation uses hourly precipitation values while preserving the observed 15-minute discharge readings.
- The network representation, reach connectivity, endpoint elevations, slope values, and travel times depend on the quality of the GIS data and processing decisions.
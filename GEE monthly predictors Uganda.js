/**
 * Uganda monthly environmental predictors for RVF suitability modelling
 * Mapping Rift Valley Fever Suitability and One Health Surveillance Priorities in
 * Uganda Using Machine Learning
 * -----------------------------------------------------------------------------
 * Exports to Google Drive (folder: Uganda_Aedes_Data), all at 1 km, EPSG:4326:
 *   Per month (2013–2024):
 *     • Uganda_YYYY_MM_continuous.tif (Float32, 7 bands):
 *         precip_mm, tmin_c, tmax_c, tmean_c, wind_speed_ms, NDVI, MNDWI
 *   Once:
 *     • uganda_static_topography.tif  (Float32): elevation_m, slope_deg, aspect_deg
 *
 * Land cover is produced by the separate script (native 500 m, annual), because the
 * R pipeline builds land-cover fractions by aggregating 500 m → 1 km itself.
 *
 * Sources: CHIRPS (precip), ERA5-Land hourly (temperature, wind),
 *          MOD13A2 (NDVI), MOD09GA (MNDWI), SRTM (topography).
 * Run: paste into https://code.earthengine.google.com → Run → start each task in the Tasks tab.
 * Author: Emmanuel Hasahya
 */


// ── 0. Study area ────────────────────────────────────────────────────────────
var uganda = ee.FeatureCollection('FAO/GAUL/2015/level0')
               .filter(ee.Filter.eq('ADM0_NAME', 'Uganda'));
var ugandaGeometry = uganda.geometry();

Map.centerObject(uganda, 6);
Map.addLayer(uganda, {color: 'blue'}, 'Uganda boundary');


// ── 1. Helpers ───────────────────────────────────────────────────────────────

// Reduce a collection by mean/sum/min/max; if the month is empty, return `fallback`.
// NOTE: an empty month is filled with a constant, not NA — check the console counts.
function safeAggregate(collection, band, reducerType, fallback, newName) {
  var col  = ee.ImageCollection(collection).select([band]);
  var size = col.size();
  var reduced = ee.Image(ee.Algorithms.If(size.gt(0),
    ee.Algorithms.If(reducerType === 'mean', col.mean(),
      ee.Algorithms.If(reducerType === 'sum', col.sum(),
        ee.Algorithms.If(reducerType === 'min', col.min(),
          ee.Algorithms.If(reducerType === 'max', col.max(), col.mean())))),
    ee.Image.constant(fallback)));
  return ee.Image(reduced).rename(newName || band);
}

// Wind speed = sqrt(u² + v²) from the 10 m wind components.
function safeWindSpeed(collection, uBand, vBand, fallback, newName) {
  var colU = ee.ImageCollection(collection).select([uBand]);
  var colV = ee.ImageCollection(collection).select([vBand]);
  var u = ee.Image(ee.Algorithms.If(colU.size().gt(0), colU.mean(),
            ee.Image.constant(fallback).rename(uBand)));
  var v = ee.Image(ee.Algorithms.If(colV.size().gt(0), colV.mean(),
            ee.Image.constant(fallback).rename(vBand)));
  return u.pow(2).add(v.pow(2)).sqrt().rename(newName || 'wind_speed_ms');
}

// Monthly mean MNDWI = (green − SWIR) / (green + SWIR), from MOD09GA bands 4 and 6.
function calculateMNDWI(startDate, endDate) {
  var modisSR = ee.ImageCollection('MODIS/061/MOD09GA')
    .filterDate(startDate, endDate)
    .select(['sur_refl_b04', 'sur_refl_b06']);
  return safeAggregate(
    modisSR.map(function (img) {
      return img.normalizedDifference(['sur_refl_b04', 'sur_refl_b06']).rename('MNDWI');
    }),
    'MNDWI', 'mean', 0, 'MNDWI');
}

// Resample a continuous image to 1 km by mean (used for every climate/terrain layer).
function to1km(img, nativeScale) {
  return img
    .setDefaultProjection({crs: 'EPSG:4326', scale: nativeScale})
    .reduceResolution({reducer: ee.Reducer.mean(), maxPixels: 1024})
    .reproject({crs: 'EPSG:4326', scale: 1000});
}


// ── 2. Static topography (SRTM 30 m → 1 km) ─────────────────────────────────
var dem = ee.Image('USGS/SRTMGL1_003').clip(ugandaGeometry)
            .setDefaultProjection({crs: 'EPSG:4326', scale: 30});

var elevation = to1km(dem, 30).rename('elevation_m').float();
var slope     = to1km(ee.Terrain.slope(dem),  30).rename('slope_deg').float();
var aspect    = to1km(ee.Terrain.aspect(dem), 30).rename('aspect_deg').float();


// ── 3. Monthly predictor stack ──────────────────────────────────────────────
function createUgandaMonthlyData(monthYear) {
  var yearNum  = parseInt(monthYear.slice(0, 4), 10);
  var monthNum = parseInt(monthYear.slice(5, 7), 10);
  var startDate = ee.Date.fromYMD(yearNum, monthNum, 1);
  var endDate   = startDate.advance(1, 'month');   // exclusive
  print('Processing:', monthYear);

  // Precipitation: CHIRPS daily → monthly total (~5.5 km → 1 km).
  var precip = to1km(
    safeAggregate(ee.ImageCollection('UCSB-CHG/CHIRPS/DAILY').filterDate(startDate, endDate),
      'precipitation', 'sum', 50, 'precip_mm'), 5500).float();

  // Temperature: ERA5-Land hourly 2 m temperature → monthly min/mean/max, K → °C (~11 km → 1 km).
  var era5h = ee.ImageCollection('ECMWF/ERA5_LAND/HOURLY').filterDate(startDate, endDate);
  var tmin_c  = to1km(safeAggregate(era5h, 'temperature_2m', 'min',  285.15, 'tmin_k'), 11000)
                  .subtract(273.15).rename('tmin_c').float();
  var tmean_c = to1km(safeAggregate(era5h, 'temperature_2m', 'mean', 298.15, 'tmean_k'), 11000)
                  .subtract(273.15).rename('tmean_c').float();
  var tmax_c  = to1km(safeAggregate(era5h, 'temperature_2m', 'max',  310.15, 'tmax_k'), 11000)
                  .subtract(273.15).rename('tmax_c').float();

  // NDVI: monthly mean, scaled by 0.0001 (native 1 km).
  // NOTE: manuscript/Table S1 cite MOD13A3 (monthly); this uses MOD13A2 (16-day). Reconcile.
  var ndvi = safeAggregate(
      ee.ImageCollection('MODIS/061/MOD13A2').filterDate(startDate, endDate),
      'NDVI', 'mean', 0, 'NDVI_raw')
    .setDefaultProjection({crs: 'EPSG:4326', scale: 1000})
    .multiply(0.0001).rename('NDVI').float();

  // MNDWI: MOD09GA monthly mean (500 m → 1 km).
  var mndwi = to1km(calculateMNDWI(startDate, endDate), 500).rename('MNDWI').float();

  // Wind speed: ERA5-Land monthly 10 m components (~11 km → 1 km). Not used by the final model.
  var windSpeed = to1km(
    safeWindSpeed(ee.ImageCollection('ECMWF/ERA5_LAND/MONTHLY').filterDate(startDate, endDate),
      'u_component_of_wind_10m', 'v_component_of_wind_10m', 0, 'wind_speed_ms'), 11000).float();

  return ee.Image.cat([precip.rename('precip_mm'), tmin_c, tmax_c, tmean_c,
                       windSpeed, ndvi, mndwi]).clip(ugandaGeometry);
}


// ── 4. Export functions ──────────────────────────────────────────────────────

function exportStaticLayers() {
  var staticBands = ee.Image.cat([elevation, slope, aspect]).clip(ugandaGeometry);
  Export.image.toDrive({
    image: staticBands, description: 'Uganda_Static_Topography',
    folder: 'Uganda_Aedes_Data', fileNamePrefix: 'uganda_static_topography',
    region: ugandaGeometry, scale: 1000, crs: 'EPSG:4326',
    maxPixels: 1e13, fileFormat: 'GeoTIFF', formatOptions: {cloudOptimized: true}
  });
  print('Static topography export task created.');
}

// One month → one continuous GeoTIFF (7 bands, Float32).
function exportMonthlyContinuous(monthYear) {
  monthYear = monthYear.replace(/'/g, '');
  var img  = createUgandaMonthlyData(monthYear);
  var base = 'Uganda_' + monthYear.replace('-', '_');
  Export.image.toDrive({
    image: img, description: base + '_Continuous',
    folder: 'Uganda_Aedes_Data', fileNamePrefix: base + '_continuous',
    region: ugandaGeometry, scale: 1000, crs: 'EPSG:4326',
    maxPixels: 1e13, fileFormat: 'GeoTIFF', formatOptions: {cloudOptimized: true}
  });
  return base;
}


// ── 5. Months to process (Jan 2013 – Dec 2024) ──────────────────────────────
var start = ee.Date('2013-01-01');
var end   = ee.Date('2025-01-01');   // exclusive → last month is Dec 2024 (study period)

var months = ee.List.sequence(0, end.difference(start, 'month').subtract(1)).map(function (m) {
  var d = start.advance(m, 'month');
  return ee.String(d.format('YYYY')).cat('-').cat(d.format('MM'));
});
print('Total months to process:', months.size());


// ── 6. Run exports ───────────────────────────────────────────────────────────
exportStaticLayers();

months.evaluate(function (monthList) {
  print('Creating export tasks for', monthList.length, 'months');
  monthList.forEach(function (m, idx) {
    try {
      print('(' + (idx + 1) + '/' + monthList.length + ') ' + m);
      exportMonthlyContinuous(String(m));
    } catch (e) {
      print('Failed for', m, '—', e);
    }
  });
  print('Done. Start each task in the Tasks tab (top-right).');
});


// ── 7. Quick visual check (August 2023) ─────────────────────────────────────
var testStack = createUgandaMonthlyData('2023-08');
Map.addLayer(testStack.select('precip_mm'),
  {min: 0, max: 300, palette: ['white', 'blue', 'darkblue']}, 'Precip 2023-08', false);
Map.addLayer(testStack.select('NDVI'),
  {min: -0.2, max: 0.8, palette: ['brown', 'yellow', 'green', 'darkgreen']}, 'NDVI 2023-08', false);
print('Continuous bands:', testStack.bandNames());  // expect 7

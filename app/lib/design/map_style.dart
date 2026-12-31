import 'package:flutter/painting.dart';

/// The area a map file covers.
typedef MapArea = ({double west, double south, double east, double north});

/// Colours of the city map, by day and by night.
class MapInk {
  const MapInk({
    required this.earth,
    required this.water,
    required this.park,
    required this.sand,
    required this.quiet,
    required this.building,
    required this.path,
    required this.minor,
    required this.minorEdge,
    required this.major,
    required this.majorEdge,
    required this.highway,
    required this.highwayEdge,
    required this.rail,
    required this.label,
    required this.area,
    required this.halo,
    required this.waterLabel,
    required this.outside,
  });
  final String earth, water, park, sand, quiet, building, path, minor, minorEdge, major, majorEdge;
  final String highway, highwayEdge, rail, label, area, halo, waterLabel;

  /// Past the edge of the map. The city has the sea on three sides, so the sea
  /// goes on.
  final String outside;

  static Color color(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  static const day = MapInk(
    earth: '#F2EFE8',
    water: '#A5D2E6',
    park: '#C9E2B2',
    sand: '#F3E3B8',
    quiet: '#E8E5DD',
    building: '#DDD8CC',
    path: '#C6B99F',
    minor: '#FFFFFF',
    minorEdge: '#D8D3C7',
    major: '#FFF0B8',
    majorEdge: '#DEC37A',
    highway: '#FFB84A',
    highwayEdge: '#D98A1E',
    rail: '#B4AFA5',
    label: '#3D4148',
    area: '#858992',
    halo: '#FBFAF6',
    waterLabel: '#33718F',
    outside: '#A5D2E6',
  );

  static const night = MapInk(
    earth: '#131A24',
    water: '#07243A',
    park: '#14302A',
    sand: '#2A2A26',
    quiet: '#18202C',
    building: '#243044',
    path: '#33404F',
    minor: '#2C3849',
    minorEdge: '#131A24',
    major: '#4D5F78',
    majorEdge: '#131A24',
    highway: '#8FA6C4',
    highwayEdge: '#1B2635',
    rail: '#3A4658',
    label: '#D7DFEA',
    area: '#93A3BA',
    halo: '#0B1018',
    waterLabel: '#5F93B4',
    outside: '#07243A',
  );
}

/// Map style for the Protomaps layers in the bundled pack.
Map<String, Object> mapStyle(String path, MapInk ink, MapArea area) {
  Object kinds(List<String> of) => [
    'in',
    ['get', 'kind'],
    ['literal', of],
  ];
  Object width(List<num> w, [num plus = 0]) => [
    'interpolate',
    ['exponential', 1.55],
    ['zoom'],
    10,
    w[0] + plus * .4,
    13,
    w[1] + plus * .7,
    16,
    w[2] + plus,
    19,
    w[3] + plus * 1.6,
  ];
  Map<String, Object> road(
    String id,
    List<String> kind,
    String color,
    List<num> w, {
    num plus = 0,
    double min = 0,
    List<num>? dash,
  }) => {
    'id': id,
    'type': 'line',
    'source': 'pack',
    'source-layer': 'roads',
    'minzoom': min,
    'filter': kinds(kind),
    'layout': {'line-cap': dash == null ? 'round' : 'butt', 'line-join': 'round'},
    'paint': {'line-color': color, 'line-width': width(w, plus), 'line-dasharray': ?dash},
  };
  Map<String, Object> fill(String id, String layer, String color, [List<String>? kind]) => {
    'id': id,
    'type': 'fill',
    'source': 'pack',
    'source-layer': layer,
    // Buried creeks are lines in the same layer, and are not to be filled.
    'filter': [
      'all',
      [
        '==',
        ['geometry-type'],
        'Polygon',
      ],
      if (kind != null) kinds(kind),
    ],
    'paint': {'fill-color': color},
  };
  Map<String, Object> text(
    String id,
    String layer,
    String color, {
    required Object size,
    Object? filter,
    double min = 0,
    double max = 24,
    bool line = false,
    double wide = 7,
    double spaced = 0,
    bool caps = false,
  }) => {
    'id': id,
    'type': 'symbol',
    'source': 'pack',
    'source-layer': layer,
    'minzoom': min,
    'maxzoom': max,
    'filter': [
      'all',
      ['has', 'name'],
      ?filter,
    ],
    'layout': {
      'symbol-placement': line ? 'line' : 'point',
      'text-field': caps
          ? [
              'upcase',
              ['get', 'name'],
            ]
          : ['get', 'name'],
      'text-font': ['NotoSans'],
      'text-size': size,
      'text-max-width': wide,
      'text-letter-spacing': spaced,
      'text-padding': 6,
      if (line) 'symbol-spacing': 320,
    },
    'paint': {'text-color': color, 'text-halo-color': ink.halo, 'text-halo-width': 1.7, 'text-halo-blur': .3},
  };
  Object grow(num a, num b) => [
    'interpolate',
    ['linear'],
    ['zoom'],
    12,
    a,
    17,
    b,
  ];

  // The sea outside, in rings that fade the city out instead of cutting it.
  final (:west, :south, :east, :north) = area;
  List<List<double>> ring(double w, double s, double e, double n) => [
    [w, s],
    [e, s],
    [e, n],
    [w, n],
    [w, s],
  ];
  const steps = 12;
  final fade = (east - west) * .075;
  return {
    'version': 8,
    // The folder name has no space: the app bundle would escape it.
    'glyphs': 'asset://assets/map/glyphs/{fontstack}/{range}.pbf',
    'sources': {
      'pack': {'type': 'vector', 'url': 'pmtiles://file://$path', 'attribution': '© OpenStreetMap'},
      'outside': {
        'type': 'geojson',
        'data': {
          'type': 'FeatureCollection',
          'features': [
            for (var i = 0; i < steps; i++)
              {
                'type': 'Feature',
                'properties': {'step': i},
                'geometry': {
                  'type': 'Polygon',
                  'coordinates': [
                    ring(west - 2, south - 2, east + 2, north + 2),
                    ring(
                      west + fade * i / steps,
                      south + fade * i / steps * .79,
                      east - fade * i / steps,
                      north - fade * i / steps * .79,
                    ),
                  ],
                },
              },
          ],
        },
      },
    },
    'layers': [
      {
        'id': 'bg',
        'type': 'background',
        'paint': {'background-color': ink.water},
      },
      fill('earth', 'earth', ink.earth),
      fill('quiet', 'landuse', ink.quiet, const [
        'hospital', 'school', 'university', 'college', 'industrial', 'commercial', 'railway', //
        'pedestrian', 'military', 'cemetery', 'pier',
      ]),
      fill('park', 'landuse', ink.park, const [
        'park', 'nature_reserve', 'forest', 'wood', 'golf_course', 'garden', 'grass', 'grassland', //
        'scrub', 'recreation_ground', 'playground', 'pitch', 'zoo', 'national_park', 'protected_area',
      ]),
      fill('sand', 'landuse', ink.sand, const ['beach', 'sand']),
      fill('water', 'water', ink.water),
      road('path', const ['path'], ink.path, const [.2, .5, 1.3, 3], min: 14.6, dash: const [2, 1.4]),
      road('rail', const ['rail'], ink.rail, const [.3, .7, 1.4, 3], min: 12.5),
      road(
        'minor_edge',
        const ['minor_road', 'other'],
        ink.minorEdge,
        const [
          .3, .9, 8, 26, //
        ],
        plus: 1.6,
        min: 13,
      ),
      road('major_edge', const ['major_road'], ink.majorEdge, const [1, 2.8, 12, 36], plus: 1.8, min: 11.5),
      road('highway_edge', const ['highway'], ink.highwayEdge, const [1.8, 4.2, 14, 42], plus: 2),
      road('minor', const ['minor_road', 'other'], ink.minor, const [.3, .9, 8, 26]),
      road('major', const ['major_road'], ink.major, const [1, 2.8, 12, 36]),
      road('highway', const ['highway'], ink.highway, const [1.8, 4.2, 14, 42]),
      {
        'id': 'buildings',
        'type': 'fill-extrusion',
        'source': 'pack',
        'source-layer': 'buildings',
        'minzoom': 14,
        'paint': {
          'fill-extrusion-color': ink.building,
          'fill-extrusion-opacity': [
            'interpolate',
            ['linear'],
            ['zoom'],
            14,
            0,
            15,
            .82,
          ],
          'fill-extrusion-height': [
            'coalesce',
            ['get', 'height'],
            6,
          ],
          'fill-extrusion-base': [
            'coalesce',
            ['get', 'min_height'],
            0,
          ],
        },
      },
      text(
        'streets_minor',
        'roads',
        ink.label,
        size: grow(9, 13),
        min: 15,
        line: true,
        filter: kinds(const ['minor_road']),
      ),
      text(
        'streets_major',
        'roads',
        ink.label,
        size: grow(10, 14),
        min: 13.2,
        line: true,
        filter: kinds(const ['major_road', 'highway']),
      ),
      text(
        'water_names',
        'water',
        ink.waterLabel,
        size: grow(11, 14),
        min: 10.5,
        spaced: .08,
        // Names of open water are points. Lines are creeks under the streets.
        filter: [
          '==',
          ['geometry-type'],
          'Point',
        ],
      ),
      text(
        'parks',
        'pois',
        ink.area,
        size: grow(10, 13),
        min: 14,
        filter: kinds(const ['park', 'garden', 'beach', 'zoo', 'golf_course', 'cemetery']),
      ),
      text(
        'pois',
        'pois',
        ink.area,
        size: 11,
        min: 16.2,
        filter: kinds(const [
          'cafe', 'restaurant', 'bar', 'library', 'museum', 'theatre', 'cinema', 'station', 'school', //
          'hospital', 'marketplace', 'hotel', 'books', 'attraction', 'supermarket',
        ]),
      ),
      text(
        'places',
        'places',
        ink.area,
        size: grow(10.5, 15),
        min: 11.8,
        max: 15.4,
        spaced: .1,
        wide: 6,
        caps: true,
      ),
      {
        'id': 'outside',
        'type': 'fill',
        'source': 'outside',
        'paint': {'fill-color': ink.outside, 'fill-opacity': .27, 'fill-antialias': false},
      },
    ],
  };
}

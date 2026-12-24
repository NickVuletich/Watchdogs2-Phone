/// Map colours for the Protomaps layers in the bundled pack.
Map<String, Object> mapStyle(String path) {
  Map<String, Object> line(String id, String kind, String color, List<num> w, {double min = 0}) => {
    'id': id,
    'type': 'line',
    'source': 'pack',
    'source-layer': 'roads',
    'minzoom': min,
    'filter': [
      '==',
      ['get', 'kind'],
      kind,
    ],
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {
      'line-color': color,
      'line-width': [
        'interpolate',
        ['exponential', 1.6],
        ['zoom'],
        11,
        w[0],
        16,
        w[1],
      ],
    },
  };
  Map<String, Object> fill(String id, String layer, String color) => {
    'id': id,
    'type': 'fill',
    'source': 'pack',
    'source-layer': layer,
    'paint': {'fill-color': color},
  };
  const label = {'text-color': '#F1EFE8', 'text-halo-color': '#0C0D10', 'text-halo-width': 2};
  return {
    'version': 8,
    // The folder name has no space: the app bundle would escape it.
    'glyphs': 'asset://assets/map/glyphs/{fontstack}/{range}.pbf',
    'sources': {
      'pack': {'type': 'vector', 'url': 'pmtiles://file://$path', 'attribution': '© OpenStreetMap'},
    },
    'layers': [
      {
        'id': 'bg',
        'type': 'background',
        // Past the edge of the pack the city simply ends in water.
        'paint': {'background-color': '#0A2A2C'},
      },
      fill('earth', 'earth', '#1B1D23'),
      {
        ...fill('park', 'landuse', '#1B3330'),
        'filter': [
          'in',
          ['get', 'kind'],
          [
            'literal',
            ['park', 'nature_reserve', 'forest', 'wood', 'golf_course', 'garden'],
          ],
        ],
      },
      fill('water', 'water', '#0A2A2C'),
      line('path', 'path', '#3A3D46', [.2, 2], min: 14.5),
      line('minor', 'minor_road', '#4A4D57', [.3, 5]),
      line('major', 'major_road', '#CFCCC2', [.7, 8]),
      line('highway', 'highway', '#FF6A3D', [1.6, 12]),
      {
        'id': 'buildings',
        'type': 'fill-extrusion',
        'source': 'pack',
        'source-layer': 'buildings',
        'minzoom': 13.5,
        'paint': {
          'fill-extrusion-color': '#353945',
          'fill-extrusion-opacity': .82,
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
      {
        'id': 'streets',
        'type': 'symbol',
        'source': 'pack',
        'source-layer': 'roads',
        'minzoom': 14.5,
        'filter': ['has', 'name'],
        'layout': {
          'symbol-placement': 'line',
          'text-field': ['get', 'name'],
          'text-font': ['NotoSans'],
          'text-size': 11.5,
        },
        'paint': label,
      },
      {
        'id': 'places',
        'type': 'symbol',
        'source': 'pack',
        'source-layer': 'places',
        'maxzoom': 15,
        'layout': {
          'text-field': ['get', 'name'],
          'text-font': ['NotoSans'],
          'text-size': 13,
        },
        'paint': label,
      },
    ],
  };
}

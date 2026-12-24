/// The bundled soundtrack, made by tools/make_music.py for this app.
class BundledTrack {
  const BundledTrack(this.id, this.title, this.artist, this.album, this.art);
  final String id, title, artist, album;
  final int art;
}

const bundledTracks = [
  BundledTrack('night_print', 'Night Print', 'Overcast Radio', 'Marine Layer', 13),
  BundledTrack('fog_signal', 'Fog Signal', 'Overcast Radio', 'Marine Layer', 24),
  BundledTrack('paper_tiger', 'Paper Tiger', 'The Gutters', 'Wet Ink', 28),
  BundledTrack('static_bloom', 'Static Bloom', 'm0th', 'Screenburn', 62),
  BundledTrack('halflight', 'Halflight', 'm0th', 'Screenburn', 41),
  BundledTrack('last_ferry', 'Last Ferry', 'The Gutters', 'Wet Ink', 39),
];

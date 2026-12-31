import 'package:flutter/widgets.dart';

import '../core/content/catalogue.dart';
import 'atlas/atlas.dart';
import 'cam/cam.dart';
import 'clock/clock.dart';
import 'crew/crew.dart';
import 'dash/dash.dart';
import 'deck/deck.dart';
import 'depot/depot.dart';
import 'driver/driver.dart';
import 'film/film.dart';
import 'ghosts/ghosts.dart';
import 'guide/guide.dart';
import 'ops/ops.dart';
import 'research/research.dart';
import 'rivals/rivals.dart';
import 'roll/roll.dart';
import 'scout/scout.dart';
import 'settings/settings.dart';
import 'tasks/tasks.dart';
import 'wheels/wheels.dart';

/// The one place that knows every app. [sub] is the second part of the link,
/// [item] the third.
Widget buildApp(String id, String? sub, String? item, Map<String, String> q) => switch (id) {
  'ops' => OpsApp(page: sub, item: item),
  'research' => ResearchApp(page: sub),
  'atlas' => AtlasApp(place: q['place'], lat: _number(q['lat']), lon: _number(q['lon'])),
  'wheels' => WheelsApp(vehicle: sub, dest: q['dest'], lat: _number(q['lat']), lon: _number(q['lon'])),
  'driver' => DriverApp(page: sub),
  'scout' => ScoutApp(page: sub, item: item, photo: q['photo']),
  'cam' => CamApp(lens: q['lens']),
  'roll' => RollApp(photo: sub),
  'deck' => DeckApp(page: sub),
  'crew' => ContactsApp(page: sub, edit: item == 'edit'),
  'clock' when asideOn => ClockApp(page: sub),
  'tasks' when asideOn => const TasksApp(),
  'ghosts' when asideOn => GhostsApp(page: sub),
  'film' when asideOn => FilmApp(film: sub),
  'rivals' when asideOn => RivalsApp(page: sub),
  'dash' when asideOn => DashApp(page: sub),
  'depot' => DepotApp(app: sub),
  'guide' => GuideApp(page: sub),
  'settings' => SettingsApp(section: sub),
  _ => const SizedBox(),
};

double? _number(String? s) => s == null ? null : double.tryParse(s);

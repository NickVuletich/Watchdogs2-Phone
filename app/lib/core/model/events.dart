import 'package:flutter/foundation.dart';

/// Everything that can happen in the simulated world. Each event is saved
/// before anything reacts to it, so progress can always be rebuilt.
///
/// The names are stored in the database: never rename one.
enum Ev {
  gameStarted,
  opTracked,
  opDone,
  goalCreated,
  goalStep,
  goalRemoved,
  researchUnlocked,
  lessonDone,
  traceAction,
  breakerSolved,
  vehicleBought,
  vehicleEquipped,
  vehicleFavourite,
  deliveryRequested,
  deliveryArrived,
  deliveryCancelled,
  placeVisited,
  photoTaken,
  photoDeleted,
  challengeDone,
  posted,
  liked,
  followed,
  moduleInstalled,
  moduleRemoved,
  moduleToggled,
  messageRead,
  messageReplied,
  trackPlayed,
  songIdentified,
  recordEarned,
  levelUp,
  auditDone,
  sceneRun,

  /// Test tools in Settings.
  testGrant,
  noticesRead,
  noticeCleared,
  rideDone,
  dailyDone,
  runDone,
  huntDone,
  duelDone,
  filmMade,
}

/// What an event pays. Kept inside the event so replaying gives the same total.
@immutable
class Reward {
  const Reward({this.signal = 0, this.points = 0, this.scrip = 0, this.keys = 0, this.reach = 0});

  factory Reward.fromJson(Map<String, Object?> j) => Reward(
    signal: (j['signal'] as num?)?.toInt() ?? 0,
    points: (j['points'] as num?)?.toInt() ?? 0,
    scrip: (j['scrip'] as num?)?.toInt() ?? 0,
    keys: (j['keys'] as num?)?.toInt() ?? 0,
    reach: (j['reach'] as num?)?.toInt() ?? 0,
  );

  /// Experience. Fills the level bar.
  final int signal;

  /// Research points.
  final int points;

  /// Simulated currency.
  final int scrip;

  /// Opens advanced research.
  final int keys;

  /// Simulated followers.
  final int reach;

  bool get isEmpty => signal == 0 && points == 0 && scrip == 0 && keys == 0 && reach == 0;

  Reward scale({double signal = 1, double scrip = 1, double reach = 1}) => Reward(
    signal: (this.signal * signal).round(),
    points: points,
    scrip: (this.scrip * scrip).round(),
    keys: keys,
    reach: (this.reach * reach).round(),
  );

  Map<String, Object?> toJson() => {
    if (signal != 0) 'signal': signal,
    if (points != 0) 'points': points,
    if (scrip != 0) 'scrip': scrip,
    if (keys != 0) 'keys': keys,
    if (reach != 0) 'reach': reach,
  };

  /// Short text such as "+120 signal · +2 points".
  String get label => [
    if (signal != 0) '+$signal signal',
    if (points != 0) '+$points point${points == 1 ? '' : 's'}',
    if (scrip != 0) '+$scrip scrip',
    if (keys != 0) '+$keys key${keys == 1 ? '' : 's'}',
    if (reach != 0) '+$reach reach',
  ].join(' · ');
}

@immutable
class GameEvent {
  const GameEvent(this.type, this.data, {required this.id, required this.at});

  final String id;
  final Ev type;
  final DateTime at;
  final Map<String, Object?> data;

  Reward get reward => data['reward'] is Map
      ? Reward.fromJson((data['reward']! as Map).cast<String, Object?>())
      : const Reward();

  String str(String key) => data[key] as String? ?? '';
  int integer(String key) => (data[key] as num?)?.toInt() ?? 0;
  double number(String key) => (data[key] as num?)?.toDouble() ?? 0;
  bool flag(String key) => data[key] == true;

  @override
  String toString() => '${type.name}$data';
}

/// An event that has not been saved yet. A fixed [id] makes it happen once only.
@immutable
class Draft {
  const Draft(this.type, [this.data = const {}, this.id]);
  final Ev type;
  final Map<String, Object?> data;
  final String? id;
}

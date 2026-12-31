import 'catalogue.dart';

class Question {
  const Question(this.text, this.options, this.right, this.why);
  final String text, why;
  final List<String> options;
  final int right;
}

class Lesson {
  const Lesson(this.id, this.title, this.pages, this.quiz);
  final String id, title;
  final List<String> pages;
  final List<Question> quiz;
}

/// Short, true lessons. Passing one opens a research node.
const lessons = <Lesson>[
  Lesson(
    'heat',
    'Why spikes get noticed',
    [
      'Monitoring systems rarely understand what a machine is doing. They watch how much it does.',
      'A device that normally sends ten messages an hour and suddenly sends ten thousand stands out, whatever the messages say. Defenders call the normal level a baseline.',
      'You can use this at home. If your router shows a gadget sending far more than usual, that is worth a look: update it, change its password, or unplug it.',
    ],
    [
      Question(
        'What is a baseline?',
        ['A device\'s normal activity', 'The slowest network speed', 'A kind of password'],
        0,
        'It is the usual pattern. Alarms fire when something moves away from it.',
      ),
      Question(
        'Your smart plug starts sending lots of data at night. First step?',
        ['Ignore it', 'Update it and change its password', 'Buy a second one'],
        1,
        'Updates close known holes and a new password locks out old access.',
      ),
    ],
  ),
  Lesson(
    'identity',
    'How doors decide who you are',
    [
      'Proof of identity comes in three kinds: something you know, something you have, and something you are.',
      'A password alone is one kind. A password plus a code from your phone is two, so a stolen password is not enough on its own. That is two-factor authentication.',
      'Codes by text message can be redirected. An authenticator app or a security key is stronger, because nothing travels over the phone network.',
    ],
    [
      Question(
        'Which pair is real two-factor?',
        ['Password and PIN', 'Password and security key', 'Two passwords'],
        1,
        'Know plus have. Two passwords are the same kind twice.',
      ),
      Question(
        'Which is strongest?',
        ['Code by text', 'Code by email', 'Security key'],
        2,
        'A key only answers the real site, so a fake page gets nothing.',
      ),
    ],
  ),
  Lesson(
    'framing',
    'Three ways to a better frame',
    [
      'Put the subject a third of the way in, not in the middle. The empty side gives it somewhere to look.',
      'Find lines that already exist: kerbs, cables, railings. Let them lead to the subject.',
      'Low sun is kinder than high sun. Shadows get long, colours get warm and faces stop squinting.',
    ],
    [
      Question(
        'Where should the subject usually go?',
        ['Dead centre', 'About a third of the way in', 'The bottom edge'],
        1,
        'It leaves room and creates some tension.',
      ),
      Question(
        'When is outdoor light softest?',
        ['Noon', 'Near sunrise or sunset', 'It never changes'],
        1,
        'Low light passes through more air, which softens and warms it.',
      ),
    ],
  ),
  Lesson(
    'circuits',
    'Following the current',
    [
      'Current needs a complete loop. Break the loop anywhere and everything on it stops.',
      'Parts in series share one path: one failure stops them all. Parts in parallel each have their own path, so one can fail alone.',
      'To find a fault, start at the source and test along the path. The break is between the last point that works and the first that does not.',
    ],
    [
      Question(
        'One bulb dies and the whole string goes dark. The bulbs are in...',
        ['Series', 'Parallel', 'Storage'],
        0,
        'One path, one break, no light.',
      ),
      Question(
        'Where do you start looking for a fault?',
        ['At the end', 'Anywhere', 'At the source'],
        2,
        'Work forward from what you know is good.',
      ),
    ],
  ),
];

final lessonById = {for (final l in lessons) l.id: l};

class Article {
  const Article(this.id, this.title, this.body, [this.app, this.page]);
  final String id, title, body;

  /// The app it is about, and the page of that app.
  final String? app, page;
}

/// Help for the apps on the phone.
final articles = [
  for (final a in _articles)
    if (asideOn || !asideApps.contains(a.app)) a,
];

const _articles = <Article>[
  Article(
    'start',
    'Your first ten minutes',
    'Open Contacts and answer Pica. Then open Operations: the first job is already tracked. Each step has a Go button that takes you to the right place. Finishing it pays research points, so open Research next.',
    'crew',
  ),
  Article(
    'sim',
    'What Simulated means',
    'Anything marked Simulated is fiction. The city network, the botnet, the vehicles, the passengers, the followers and the money exist only on this phone. Anything without the tag uses your real camera, position, sensors, contacts or files.',
  ),
  Article(
    'signal',
    'Signal, points, scrip, keys and reach',
    'Signal fills the bar at the top of the screen. Each level gives a research point. Scrip buys vehicles and apps. Keys open the deepest research and come from the hardest jobs. Reach is how many fictional people follow you.',
    'research',
  ),
  Article(
    'trace',
    'Using targets',
    'Open Targets in Operations, or tap a target on the map. Scan it first: that reveals its profile and the other actions. Some need research, some need a higher level. Every target is invented.',
    'ops',
    'targets',
  ),
  Article(
    'swarm',
    'The botnet, cycles and heat',
    'Machines you link on the targets page join a simulated botnet, which you find in Research. Every action costs cycles from it. They come back over time, faster with more linked nodes. Heat is how loud you have been. Above 80 everything costs double. Leave it alone and it cools.',
    'research',
    'botnet',
  ),
  Article(
    'circuits',
    'Closing circuits',
    'Open Circuits in Operations. Tap tiles to turn them until current reaches every lamp. Research in the Circuits branch gives you more time and hints.',
    'ops',
    'circuits',
  ),
  Article(
    'travel',
    'Moving around the city',
    'Maps can use your real position or a simulated one. In simulated mode, choose a place and press Travel. Faster vehicles get there sooner. Real visits count too, if you are really there.',
    'atlas',
  ),
  Article(
    'wheels',
    'Having a vehicle delivered',
    'Buy a vehicle in Car Delivery, choose a delivery point and confirm. It drives there on the map, and you get an alert when it arrives, even if the app is closed.',
    'wheels',
  ),
  Article(
    'driver',
    'Driving passengers',
    'Driver offers rides across the city. Read what the passenger wants, then set your pace. Slow down on busy streets: hard braking costs stars. Good ratings bring tips and followers. If you ride a two-wheeler, a loan car is included.',
    'driver',
  ),
  Article(
    'cam',
    'Filters and challenges',
    'Choose a filter before or after you take a photo. Photo Scout lists the photo challenges and marks them off by itself.',
    'cam',
  ),
  Article(
    'feed',
    'Posting pictures',
    'The Feed tab in Photo Scout is a fictional city feed. Post a photo from Gallery or write something, and invented people react. Nothing is ever sent anywhere.',
    'scout',
    'feed',
  ),
  Article(
    'contacts',
    'Keeping contacts',
    'Contacts holds the people you add and the fictional crew. Your own contacts are stored on this phone only. Calling, texting and writing hand over to your phone\'s own apps.',
    'crew',
  ),
  Article(
    'music',
    'Adding your own music',
    'In Music, press the add button at the top right. Files are copied into the app, so they keep playing if the original goes away. On an iPhone you can also connect the music library of the phone, at the end of the list.',
    'deck',
  ),
  Article(
    'song',
    'Naming a song',
    'Song Finder is at the top of Music. It recognises Overcast tracks by itself, with no connection. For everything else, add your own AudD key at the bottom of its page.',
    'deck',
    'find',
  ),
  Article(
    'film',
    'Cutting a film',
    'Director turns photos from Gallery into a film. Tap New film and pick photos in the order you want. Choose a style: it sets length, movement, filter and music at once. Under Shot you change one picture and put words on it. Make the video, then save it to your photo library.',
    'film',
  ),
  Article(
    'clock',
    'Alarms that really ring',
    'Clock uses the alarms of the iPhone, so they ring in silent mode and while Halftone is closed. The phone asks once whether that is allowed. Without it Clock falls back to notifications, which a silent phone does not play. Timers work the same way.',
    'clock',
  ),
  Article(
    'tasks',
    'Three challenges a day',
    'Challenges change at midnight, the two of the week on Monday. Do what the ticket says in its app. Then come back and collect it. All three of a day make a row, and every day in the row pays a tenth more.',
    'tasks',
  ),
  Article(
    'rivals',
    'Duels with somebody else',
    'Rivals gives both players the same circuit. On one phone you sit across from each other. With two iPhones, both tap A phone nearby and wait a moment. Light a quarter of the board to earn a surge. The names on the boards of the week are made up, only your score is real.',
    'rivals',
  ),
  Article(
    'dash',
    'Running the streets',
    'Street Run has two ways to play. In the city you swipe at corners to follow the chips along the real streets. On foot it draws a round from where you stand, and the checkpoints count when you are really there. Look up before you cross: the phone does not know about traffic.',
    'dash',
  ),
  Article(
    'ghosts',
    'Catching phantoms',
    'Phantoms float in front of your camera. Turn round, because they come from every side, and the radar shows where. Tap one to throw the net. The phone knows its direction but not the room, so they can seem to pass through walls. Clear some space around you first.',
    'ghosts',
  ),
  Article(
    'home',
    'Rearranging the home screen',
    'Hold an app to pick it up, then drop it where you want it. Swipe up anywhere on the home screen for all apps and search. Swipe down for alerts.',
  ),
  Article(
    'lights',
    'Controlling your lights',
    'Home control in Settings switches the lights of your own Home Assistant server. Until you connect one, it shows a demo flat.',
    'settings',
    'home',
  ),
  Article(
    'backup',
    'Backing up',
    'Settings can save everything you have done to one file, and restore it. Do this before you delete the app. The file holds your contacts too, so keep it somewhere private. Service keys are never included.',
    'settings',
    'storage',
  ),
];

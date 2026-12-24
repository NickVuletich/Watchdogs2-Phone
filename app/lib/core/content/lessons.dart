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
  const Article(this.id, this.title, this.body, [this.app]);
  final String id, title, body;
  final String? app;
}

const articles = <Article>[
  Article(
    'start',
    'Your first ten minutes',
    'Open Crew and answer Pica. Then open Ops: the first job is already tracked. Each step has a Go button that takes you to the right app. Finishing it pays research points, so open Research next.',
    'crew',
  ),
  Article(
    'sim',
    'What SIM means',
    'Anything marked SIM is fiction. The city network, the vehicles, the followers and the money exist only on this phone. Anything without the tag uses your real camera, position, sensors or files.',
  ),
  Article(
    'signal',
    'Signal, points, scrip, keys and reach',
    'Signal fills the bar at the top of the screen. Each level gives a research point. Scrip buys vehicles and apps. Keys open the deepest research and come from the hardest jobs. Reach is how many fictional people follow you.',
    'research',
  ),
  Article(
    'swarm',
    'Cycles and heat',
    'Every action in Trace costs cycles. They come back over time, faster with more linked nodes. Heat is how loud you have been. Above 80 everything costs double. Leave it alone and it cools.',
    'swarm',
  ),
  Article(
    'trace',
    'Using Trace',
    'Choose a node on the diagram and scan it first. That reveals its profile and the other actions. Some need research, some need a higher level.',
    'trace',
  ),
  Article(
    'travel',
    'Moving around the city',
    'Atlas can use your real position or a simulated one. In simulated mode, choose a place and press Travel. Faster vehicles get there sooner. Real visits count too, if you are really there.',
    'atlas',
  ),
  Article(
    'wheels',
    'Having a vehicle delivered',
    'Buy a vehicle in Wheels, choose a drop point and confirm. It drives there on the map, and you get an alert when it arrives, even if the app is closed.',
    'wheels',
  ),
  Article(
    'cam',
    'Filters and challenges',
    'Choose a filter before or after you take a photo. Scout lists the photo challenges and marks them off by itself.',
    'cam',
  ),
  Article(
    'music',
    'Adding your own music',
    'In Deck, open Library and press Import. Files are copied into the app, so they keep playing if the original goes away.',
    'deck',
  ),
  Article(
    'song',
    'Naming a song',
    'Earshot recognises Overcast tracks by itself, with no connection. For everything else, add your own AudD key in Earshot\'s settings.',
    'earshot',
  ),
  Article(
    'home',
    'Rearranging the home screen',
    'Hold an app to pick it up, then drop it where you want it. Swipe up anywhere on the home screen for all apps and search. Swipe down for alerts.',
  ),
  Article(
    'backup',
    'Backing up',
    'Settings can save everything you have done to one file, and restore it. Do this before you delete the app. Service keys are never included.',
    'settings',
  ),
];

import 'package:flutter/painting.dart';

import '../../design/tokens.dart';

/// Fictional crew and accounts.
class Person {
  const Person(this.id, this.name, this.handle, this.bio, this.color, {this.crew = false});
  final String id, name, handle, bio;
  final Color color;
  final bool crew;
}

const people = <Person>[
  Person(
    'pica',
    'Pica',
    'pica.press',
    'Runs the Press Room. Sets type by hand and trouble by habit.',
    Hue.flare,
    crew: true,
  ),
  Person('kern', 'Kern', 'kern.motors', 'Fixes vehicles. Talks to them too.', Hue.brass, crew: true),
  Person('moth', 'Moth', 'm0th', 'Lives near bright screens.', Hue.dusk, crew: true),
  Person(
    'gutter',
    'Gutter',
    'gutter.journal',
    'Writes the paper nobody can shut down.',
    Hue.tide,
    crew: true,
  ),
  Person('meridian', 'Meridian Civic', 'meridian', 'Better scores. Better streets. Better you.', Hue.paper),
  Person('baytide', 'Bay Tide', 'baytide', 'Fog, ferries and other slow news.', Hue.leaf),
  Person('overcast', 'Overcast Radio', 'overcast.fm', 'Broadcasting from under the marine layer.', Hue.rose),
];

final personById = {for (final p in people) p.id: p};

class Post {
  const Post(this.id, this.author, this.text, this.likes, {this.after, this.art = 0});
  final String id, author, text;
  final int likes;

  /// Appears once this operation is finished. Null means from the start.
  final String? after;

  /// Seed for generated artwork, or 0 for text only.
  final int art;
}

const posts = <Post>[
  Post('p1', 'meridian', 'Your Halo score updates every nine seconds. Because you do.', 4120, art: 11),
  Post(
    'p2',
    'baytide',
    'Fog bank rolling through the Gate at 6:40. Somebody turned the city down to 60%.',
    212,
    art: 23,
  ),
  Post('p3', 'gutter', 'Asked Meridian who audits Halo. They sent me a fruit basket.', 890),
  Post(
    'p4',
    'kern',
    'If your engine light has been on since spring, that is not a light. That is a lifestyle.',
    156,
  ),
  Post('p5', 'overcast', 'Tonight: three hours of tape hiss and one good song.', 98, art: 31),
  Post(
    'p6',
    'moth',
    'every camera in the park is pointed at the same tree. i respect it',
    341,
    after: 'op_wake',
  ),
  Post('p7', 'pica', 'New ink is in. It smells like a decision.', 77, after: 'op_wake', art: 47),
  Post(
    'p8',
    'gutter',
    'FRONT PAGE: the parking kiosks have been overcharging since March. We have the receipts. Literally.',
    2310,
    after: 'op_change',
    art: 52,
  ),
  Post(
    'p9',
    'meridian',
    'We are aware of a minor lighting event on Market Street. Scores are unaffected.',
    88,
    after: 'op_flicker',
  ),
  Post(
    'p10',
    'baytide',
    'Every light on Market went green at once. A bus driver cried.',
    1740,
    after: 'op_wave',
    art: 63,
  ),
  Post('p11', 'moth', 'relay 7 says hi', 996, after: 'op_relay'),
  Post(
    'p12',
    'gutter',
    'Halo scored its own architect a 212. She laughed for a full minute.',
    5120,
    after: 'op_anselm',
    art: 71,
  ),
  Post(
    'p13',
    'pica',
    'Eleven seconds. The whole city looked up. That is all we ever wanted.',
    9800,
    after: 'op_halo',
    art: 88,
  ),
];

/// One message in a conversation. [choices] are the replies you can send.
class Message {
  const Message(this.id, this.text, {this.after, this.choices = const [], this.answers = const []});
  final String id, text;

  /// Operation that must be finished before it arrives.
  final String? after;
  final List<String> choices, answers;
}

const threads = <String, List<Message>>{
  'pica': [
    Message(
      'pica1',
      'You found the phone. Good. It only turns on for people who keep their hands busy.',
      choices: ['Who is this?', 'What do you need?'],
      answers: [
        'Pica. I run a printing press nobody has a licence for.',
        'Straight to it. I like that. Open Ops and take the first job.',
      ],
    ),
    Message(
      'pica2',
      'You woke the kiosks up. They were lonely. Meridian leaves everything on the factory password.',
      after: 'op_wake',
      choices: ['What is Meridian?', 'Too easy'],
      answers: [
        'The company that gives everyone in this city a number. We are going to print the maths.',
        'It gets less easy. Spend your research points before you need them.',
      ],
    ),
    Message(
      'pica3',
      'Relay 7 is just a box. Boxes open. Then we go for the tower.',
      after: 'op_relay',
      choices: ['Ready', 'Are you sure?'],
      answers: ['Then get Ines on our side first.', 'No. That is what makes it news.'],
    ),
    Message(
      'pica4',
      'Did you see it? Eleven seconds of stars over Market Street.',
      after: 'op_halo',
      choices: ['What now?', 'Worth it'],
      answers: ['Now we print. There is always a morning edition.', 'Every drop of ink.'],
    ),
  ],
  'kern': [
    Message(
      'kern1',
      'Pica says you need wheels. The Gnat is yours. Try not to love it.',
      choices: ['Thanks', 'Got anything faster?'],
      answers: ['It answers to its name.', 'I have got everything. You have got a scooter budget.'],
    ),
    Message(
      'kern2',
      'Heard the drop went clean. Come back when you have scrip and bad intentions.',
      after: 'op_wheels',
      choices: ['Soon', 'What should I buy?'],
      answers: ['Engine is warm.', 'The Ream. Everyone laughs at the van until they need the van.'],
    ),
  ],
  'moth': [
    Message(
      'moth1',
      'every node you link makes the swarm bigger. bigger swarm, more cycles. dont let the heat climb',
      after: 'op_wake',
      choices: ['What is heat?', 'Got it'],
      answers: [
        'how loud you are. over 80 and everything costs double. it cools down if you stop',
        'good. scan first, always. its cheap',
      ],
    ),
    Message(
      'moth2',
      'found a circuit puzzle in the relay firmware. no idea who hides a puzzle in firmware. open breaker',
      after: 'op_change',
      choices: ['On it', 'Why me?'],
      answers: ['turn the tiles, close the loop', 'your hands are steadier. i had nine coffees'],
    ),
  ],
  'gutter': [
    Message(
      'gutter1',
      'I need pictures. Not good ones. True ones. Post them on Chorus and people will follow.',
      after: 'op_wake',
      choices: ['Paid?', 'Anything specific?'],
      answers: [
        'In reach. Reach is better than money until rent.',
        'High places. Painted walls. Anything Meridian cropped out.',
      ],
    ),
    Message(
      'gutter2',
      'Your numbers are climbing. Mine too. Somebody at Meridian is having a terrible week.',
      after: 'op_wave',
      choices: ['Good', 'Careful'],
      answers: ['Extremely.', 'I have been careful for nine years. It is boring.'],
    ),
  ],
};

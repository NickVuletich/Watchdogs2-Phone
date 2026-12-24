import 'package:flutter/painting.dart';

import '../../design/tokens.dart';

/// What a passenger pays attention to.
enum Mood {
  hurry('In a hurry', 'Drive fast where the street is free.'),
  smooth('Wants it smooth', 'Stay calm all the way.'),
  easy('Easy-going', 'A steady pace is just right.');

  const Mood(this.label, this.advice);
  final String label, advice;
}

/// A fictional passenger. [right] is the answer they hope for.
class Rider {
  const Rider(
    this.id,
    this.name,
    this.mood,
    this.color, {
    required this.hello,
    required this.asks,
    required this.answers,
    required this.right,
  });
  final String id, name, hello, asks;
  final Mood mood;
  final Color color;
  final List<String> answers;
  final int right;
}

const riders = <Rider>[
  Rider(
    'odile',
    'Odile Marsh',
    Mood.hurry,
    Hue.flare,
    hello: 'My rehearsal started four minutes ago. I am the drummer.',
    asks: 'Can I practise on the dashboard?',
    answers: ['Go ahead', 'Please do not'],
    right: 0,
  ),
  Rider(
    'benno',
    'Benno Achterberg',
    Mood.smooth,
    Hue.brass,
    hello: 'There is a wedding cake on my lap. Three floors. No sudden moves.',
    asks: 'Should we open a window? The icing is sweating.',
    answers: ['Window down', 'Heating up'],
    right: 0,
  ),
  Rider(
    'suri',
    'Suri Valdez',
    Mood.easy,
    Hue.tide,
    hello: 'No rush. I left early for the first time in my life.',
    asks: 'Do you ever turn the music off and just listen to the hills?',
    answers: ['Let us try it', 'I like the radio'],
    right: 0,
  ),
  Rider(
    'halvard',
    'Halvard Pike',
    Mood.hurry,
    Hue.dusk,
    hello: 'The last ferry leaves without me every single day. Not today.',
    asks: 'Do you know a shortcut?',
    answers: ['The main road is quicker', 'I know an alley'],
    right: 0,
  ),
  Rider(
    'nettie',
    'Nettie Quan',
    Mood.smooth,
    Hue.leaf,
    hello: 'I have just had eye drops. Everything is a watercolour.',
    asks: 'Is that a dog or a mailbox?',
    answers: ['Definitely a dog', 'A mailbox, sorry'],
    right: 1,
  ),
  Rider(
    'corvin',
    'Corvin Slate',
    Mood.easy,
    Hue.amber,
    hello: 'Take your time. My meeting is with my own sofa.',
    asks: 'What does your Halo score say about you?',
    answers: ['I never look', 'Seven hundred and proud'],
    right: 0,
  ),
  Rider(
    'imke',
    'Imke Dorsey',
    Mood.hurry,
    Hue.tide,
    hello: 'The museum closes in nine minutes and I need one look at a painting.',
    asks: 'Would you wait while I run in?',
    answers: ['Of course', 'That costs extra'],
    right: 0,
  ),
  Rider(
    'tobiah',
    'Tobiah Wren',
    Mood.smooth,
    Hue.dusk,
    hello: 'My cat is in this box. She has opinions about corners.',
    asks: 'She is singing. Does it bother you?',
    answers: ['She has range', 'A little'],
    right: 0,
  ),
  Rider(
    'pilar',
    'Pilar Osei',
    Mood.easy,
    Hue.brass,
    hello: 'I moved here yesterday. Everything is uphill, is that legal?',
    asks: 'Which hill is the best one?',
    answers: ['Bernal, at sunset', 'They are all the same'],
    right: 0,
  ),
  Rider(
    'jasper',
    'Jasper Lund',
    Mood.hurry,
    Hue.leaf,
    hello: 'I am a baker, it is late, and the dough does not wait.',
    asks: 'Pretzel?',
    answers: ['Always', 'Not in the car'],
    right: 0,
  ),
  Rider(
    'wilhelmina',
    'Wilhelmina Tak',
    Mood.smooth,
    Hue.flare,
    hello: 'I am knitting. If you brake hard, this sleeve becomes a scarf.',
    asks: 'Blue or green for the other sleeve?',
    answers: ['The same colour', 'One of each'],
    right: 1,
  ),
  Rider(
    'ravi',
    'Ravi Castellan',
    Mood.easy,
    Hue.amber,
    hello: 'I write reviews of bus stops. Today I am cheating.',
    asks: 'Off the record: best bus stop in the city?',
    answers: ['The one with the bench', 'I drive a car'],
    right: 0,
  ),
];

final riderById = {for (final r in riders) r.id: r};

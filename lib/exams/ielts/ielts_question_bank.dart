import 'dart:math';

import '../exam_module.dart';

/// Original IELTS-style practice questions (written for BandUp, not taken
/// from past papers). Part 1 = one "about you" set + one everyday-topic set,
/// three questions each, so every test has 6 questions like the mockup.
abstract final class IeltsQuestionBank {
  static const aboutYou = [
    [
      'Do you work or are you a student?',
      'What do you enjoy most about your work or studies?',
      'Is there anything you would like to change about it?',
    ],
    [
      'Where is your hometown?',
      'What do you like most about living there?',
      'How has your hometown changed in recent years?',
    ],
    [
      'Do you live in a house or an apartment?',
      'Which room in your home do you spend the most time in?',
      'Would you like to move somewhere else in the future?',
    ],
  ];

  static const everyday = [
    [
      'How often do you read books?',
      'What kind of books did you enjoy as a child?',
      'Do you prefer reading on paper or on a screen?',
    ],
    [
      'Do you like cooking?',
      'What is a popular dish in your country?',
      'Do you think people eat more healthily now than in the past?',
    ],
    [
      'How do you usually spend your weekends?',
      'Do you prefer relaxing at home or going out?',
      'Is there a new hobby you would like to try?',
    ],
    [
      'Do you use public transport often?',
      'How do most people travel to work in your city?',
      'What could make public transport better where you live?',
    ],
    [
      'What kind of music do you listen to?',
      'Did you learn to play an instrument at school?',
      'Do you think music is important for children?',
    ],
    [
      'How much time do you spend on your phone each day?',
      'Which app do you use the most?',
      'Do you ever try to use your phone less?',
    ],
  ];

  static const cueCards = [
    CueCard(
      topic: 'Describe a book you enjoyed reading.',
      prompts: ['what the book was', 'when you read it', 'what it was about'],
      closing: 'and explain why you enjoyed it.',
    ),
    CueCard(
      topic: 'Describe a place you would like to visit.',
      prompts: [
        'where it is',
        'how you know about it',
        'what you would do there',
      ],
      closing: 'and explain why you would like to visit it.',
    ),
    CueCard(
      topic: 'Describe a person who has helped you.',
      prompts: [
        'who the person is',
        'how you know them',
        'how they helped you',
      ],
      closing: 'and explain how you felt about their help.',
    ),
    CueCard(
      topic: 'Describe a skill you learned recently.',
      prompts: [
        'what the skill is',
        'how you learned it',
        'how long it took you',
      ],
      closing: 'and explain why you wanted to learn it.',
    ),
    CueCard(
      topic: 'Describe a memorable celebration you attended.',
      prompts: [
        'what the celebration was',
        'where it took place',
        'who was there',
      ],
      closing: 'and explain why it was memorable.',
    ),
    CueCard(
      topic: 'Describe a piece of technology you find useful.',
      prompts: [
        'what it is',
        'when you started using it',
        'how often you use it',
      ],
      closing: 'and explain why you find it useful.',
    ),
    CueCard(
      topic: 'Describe a time you had to make a difficult decision.',
      prompts: [
        'what the decision was',
        'when you made it',
        'what options you had',
      ],
      closing: 'and explain how you felt after deciding.',
    ),
    CueCard(
      topic: 'Describe a goal you hope to achieve in the future.',
      prompts: [
        'what the goal is',
        'when you set it',
        'what you are doing to reach it',
      ],
      closing: 'and explain why this goal matters to you.',
    ),
  ];

  /// Part 3 questions per cue card topic: more abstract, about society.
  static const discussion = <String, List<String>>{
    'Describe a book you enjoyed reading.': [
      'Why do you think some people stop reading books as adults?',
      'Should schools let children choose what they read?',
      'Will printed books disappear in the future?',
      'How do films change the way people see famous books?',
    ],
    'Describe a place you would like to visit.': [
      'Why do people enjoy travelling to other countries?',
      'How can tourism harm the places people visit?',
      'Is it better to travel alone or in a group?',
      'How might travel change in the next twenty years?',
    ],
    'Describe a person who has helped you.': [
      'Why are some people more willing to help others?',
      'Should helping the community be part of school life?',
      'Do people help their neighbours less than in the past?',
      'Who should look after elderly people: families or the government?',
    ],
    'Describe a skill you learned recently.': [
      'Which skills will be most important for young people in the future?',
      'Is it better to learn a skill from a teacher or online?',
      'Why do adults often find it hard to learn new things?',
      'Should employers pay for their staff to learn new skills?',
    ],
    'Describe a memorable celebration you attended.': [
      'Why are traditional celebrations important to a culture?',
      'Do people spend too much money on celebrations?',
      'How have celebrations in your country changed over time?',
      'Should national holidays be the same in every region?',
    ],
    'Describe a piece of technology you find useful.': [
      'Has technology made people\'s lives easier or more stressful?',
      'Should children be allowed to use smartphones?',
      'How has technology changed the way people work?',
      'Do older people benefit from technology as much as young people?',
    ],
    'Describe a time you had to make a difficult decision.': [
      'Why do some people find it hard to make decisions?',
      'Should young people ask their parents before big decisions?',
      'Do people today have too many choices?',
      'What decisions should governments make for citizens?',
    ],
    'Describe a goal you hope to achieve in the future.': [
      'Why is it important for people to set goals?',
      'Do schools put too much pressure on students to succeed?',
      'Is money the main reason people want to succeed?',
      'How do the goals of young people differ from older generations?',
    ],
  };

  static MockTestScript pick(Random random) {
    final card = cueCards[random.nextInt(cueCards.length)];
    return MockTestScript(
      interviewQuestions: [
        ...aboutYou[random.nextInt(aboutYou.length)],
        ...everyday[random.nextInt(everyday.length)],
      ],
      cueCard: card,
      discussionQuestions: discussionFor(card),
    );
  }

  static List<String> discussionFor(CueCard card) =>
      discussion[card.topic] ?? const [];
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zamlang/api.dart';
import 'package:zamlang/audio.dart';
import 'package:zamlang/main.dart';
import 'package:zamlang/state.dart';

/// A tiny in-memory stand-in for the Flask API: one course, one lesson with
/// one multiple-choice exercise whose answer is "Mwapoleni".
http.Client fakeBackend() {
  var xp = 0;
  return MockClient((request) async {
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    final user = {'id': 1, 'username': 'chanda', 'display_name': 'Chanda'};
    final path = request.url.path;

    if (path == '/api/auth/signup') return json({'token': 't', 'user': user}, 201);
    if (path == '/api/me') return json({'user': user, 'xp': xp, 'streak': xp > 0 ? 1 : 0});
    if (path == '/api/courses') {
      return json({
        'courses': [
          {'language': 'bemba', 'name': 'Bemba', 'native_name': 'Ichibemba', 'draft': true, 'lesson_count': 1, 'completed_count': xp > 0 ? 1 : 0},
          {'language': 'tonga', 'name': 'Tonga', 'native_name': 'ChiTonga', 'draft': false, 'coming_soon': true,
           'lesson_count': 0, 'completed_count': 0}
        ]
      });
    }
    if (path == '/api/courses/bemba') {
      return json({
        'language': 'bemba', 'name': 'Bemba', 'native_name': 'Ichibemba', 'draft': true,
        'units': [
          {'title': 'Greetings', 'lessons': [{'id': 'greet_hello', 'title': 'Hello', 'done': xp > 0, 'unlocked': true}]}
        ],
      });
    }
    if (path == '/api/lessons/bemba/greet_hello/start') {
      return json({
        'attempt_id': 7,
        'lesson': {
          'id': 'greet_hello',
          'title': 'Hello',
          'words': [{'word': 'Mwapoleni', 'meaning': 'Hello', 'audio': '/a/mwapoleni'}],
        },
        'exercises': [
          {'index': 0, 'type': 'multiple_choice', 'prompt': 'Hello', 'instruction': 'Choose the Bemba meaning',
           'prompt_audio': null, 'options': ['Natotela', 'Mwapoleni', 'Awe'],
           // "Awe" has no clip yet.
           'option_audio': {'Natotela': '/a/natotela', 'Mwapoleni': '/a/mwapoleni'}}
        ],
      });
    }
    if (path == '/api/attempts/7/answer') {
      final correct = (jsonDecode(request.body) as Map)['response'] == 'Mwapoleni';
      return json({
        'correct': correct, 'typo': false, 'expected': 'Mwapoleni', 'expected_audio': '/a/mwapoleni',
        'remaining': correct ? 0 : 1,
      });
    }
    if (path == '/api/attempts/7/complete') {
      xp = 15;
      return json({'xp': 15, 'accuracy': 0.5, 'total_xp': 15, 'streak': 1});
    }
    return json({'error': 'Not found.'}, 404);
  });
}

/// Records which clips and sounds the app plays.
class FakeSpeaker implements Speaker {
  final played = <String>[];
  final effects = <SoundEffect>[];

  @override
  Future<void> play(String? url) async {
    if (url != null) played.add(url);
  }

  @override
  Future<void> effect(SoundEffect effect) async => effects.add(effect);

  @override
  Future<void> preloadEffects() async {}

  @override
  Future<void> stop() async {}
}

Future<void> tapText(WidgetTester tester, String text) async {
  // Scroll it into view first: on a small phone, buttons can be below the fold.
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign up, play a lesson with one mistake, earn XP', (tester) async {
    // A small phone screen: any layout overflow fails the test.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final speaker = FakeSpeaker();
    final state = AppState(ApiClient(baseUrl: 'http://test', httpClient: fakeBackend()), speaker: speaker);
    await state.restore();
    await tester.pumpWidget(ZamlangApp(state: state));
    await tester.pumpAndSettle();

    // Welcome screen, then sign up
    expect(find.text("Let's get started"), findsOneWidget);
    await tapText(tester, "Let's get started");
    expect(find.text('Create your account'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'chanda');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'mwapoleni123');
    await tapText(tester, 'Create account');
    expect(find.text('Muli shani, Chanda!'), findsOneWidget);
    expect(find.text('0 of 1 lessons done'), findsOneWidget);

    // Planned languages are listed but can't be opened yet.
    expect(find.text('Coming soon'), findsOneWidget);
    await tapText(tester, 'Tonga');
    expect(find.text('Tonga lessons are on the way. Check back soon!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // let the message go
    await tester.pumpAndSettle();

    // Course path → lesson intro
    await tapText(tester, '0 of 1 lessons done');
    await tapText(tester, 'Hello');
    expect(find.text('New words'), findsOneWidget);
    await tester.tap(find.byTooltip('Listen'));
    expect(speaker.played, ['/a/mwapoleni']);
    await tapText(tester, 'Start lesson');
    // An English prompt has no audio, so nothing plays by itself.
    expect(speaker.played, hasLength(1));

    // Wrong answer first: picking an option reads it aloud; checking buzzes,
    // then reads the correct answer once the buzz is over (the fake buzz
    // finishes at once).
    speaker.played.clear();
    await tapText(tester, 'Natotela');
    await tapText(tester, 'Check');
    expect(find.text('Not quite'), findsOneWidget);
    expect(find.text('Correct answer: Mwapoleni'), findsOneWidget);
    expect(speaker.effects, [SoundEffect.wrong]);
    expect(speaker.played, ['/a/natotela', '/a/mwapoleni']);
    await tapText(tester, 'Continue');

    // An option without a clip is silent.
    speaker.played.clear();
    await tapText(tester, 'Awe');
    expect(speaker.played, isEmpty);
    await tapText(tester, 'Mwapoleni');
    await tapText(tester, 'Check');
    expect(find.text('Correct!'), findsOneWidget);
    expect(speaker.effects, [SoundEffect.wrong, SoundEffect.correct]);
    await tapText(tester, 'Continue');

    // Results, and the stats reach the app bar
    expect(find.text('Lesson complete!'), findsOneWidget);
    expect(find.text('+15'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    await tapText(tester, 'Continue');
    expect(find.text("15 XP"), findsOneWidget);
  });
}

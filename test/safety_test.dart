import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:favorite_places/data/sample_posts.dart';
import 'package:favorite_places/l10n/app_localizations.dart';
import 'package:favorite_places/providers/auth_provider.dart';
import 'package:favorite_places/providers/comments_provider.dart';
import 'package:favorite_places/providers/social_provider.dart';
import 'package:favorite_places/providers/user_palces.dart';
import 'package:favorite_places/screens/profile.dart';
import 'package:favorite_places/theme/app_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'me';
}

/// A tiny in-memory Firestore: enough for deleteAccountData and for the
/// empty lists the profile screen listens to.
class _Db extends Fake implements FirebaseFirestore {
  _Db([this.docs = const {}]);

  /// Documents by path.
  final Map<String, Map<String, dynamic>> docs;
  final deleted = <String>[];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Col(this, path);

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _Ref(this, path);

  @override
  WriteBatch batch() => _Batch(this);
}

// ignore: subtype_of_sealed_class
class _Col extends Fake implements CollectionReference<Map<String, dynamic>> {
  _Col(this.db, this.path, [this.owner]);

  final _Db db;
  @override
  final String path;
  final String? owner;

  List<_Snap> get _docs => [
    for (final MapEntry(:key, :value) in db.docs.entries)
      if (key.startsWith('$path/') &&
          !key.substring(path.length + 1).contains('/') &&
          (owner == null || value['ownerUid'] == owner))
        _Snap(_Ref(db, key), value),
  ];

  // where(..., isEqualTo:) has many parameters; only that one is used.
  @override
  dynamic noSuchMethod(Invocation invocation) => invocation.memberName == #where
      ? _Col(db, path, invocation.namedArguments[#isEqualTo] as String)
      : super.noSuchMethod(invocation);

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _Query(_docs);

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => Stream.value(_Query(_docs));
}

class _Query extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  _Query(this.docs);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

// ignore: subtype_of_sealed_class
class _Snap extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _Snap(this.reference, this._data);

  @override
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic> _data;

  @override
  String get id => reference.id;

  @override
  Map<String, dynamic> data() => _data;
}

// ignore: subtype_of_sealed_class
class _DocSnap extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _DocSnap(this._data);

  final Map<String, dynamic>? _data;

  @override
  Map<String, dynamic>? data() => _data;
}

// ignore: subtype_of_sealed_class
class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Ref(this.db, this.path);

  final _Db db;
  @override
  final String path;

  @override
  String get id => path.split('/').last;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _DocSnap(db.docs[path]);
}

class _Batch extends Fake implements WriteBatch {
  _Batch(this.db);

  final _Db db;
  final _pending = <String>[];

  @override
  void delete(DocumentReference document) => _pending.add(document.path);

  @override
  Future<void> commit() async {
    for (final path in _pending) {
      db.docs.remove(path);
      db.deleted.add(path);
    }
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test(
    'deleteAccountData removes what the user owns, and nothing else',
    () async {
      final db = _Db({
        'users/me': {'usernameLower': 'khaled'},
        'usernames/khaled': {'uid': 'me'},
        'places/p1': {'ownerUid': 'me'},
        'places/p2': {'ownerUid': 'ana'},
        'photos/f1': {'ownerUid': 'me'},
        'photos/f2': {'ownerUid': 'ana'},
        'users/me/following/ana': {},
        'users/ana/followers/me': {},
        'users/me/followers/bo': {},
        'users/bo/following/me': {},
        'users/me/blocked/cy': {},
        'users/ana': {'usernameLower': 'ana'},
      });

      await Social(db).deleteAccountData('me');

      expect(
        db.docs.keys,
        unorderedEquals(['places/p2', 'photos/f2', 'users/ana']),
      );
      // The profile and its username go last, together.
      expect(db.deleted.skip(db.deleted.length - 2), [
        'users/me',
        'usernames/khaled',
      ]);
    },
  );

  test('comments of blocked people are hidden', () async {
    // A sample post with at least two comments.
    final placeId = [for (var i = 0; i < 50; i++) '${samplePrefix}post$i']
        .firstWhere((id) => sampleComments(id).length >= 2);
    final blockedUid = sampleComments(placeId).first.uid;
    final container = ProviderContainer(
      overrides: [
        blockedIdsProvider.overrideWith((ref) => Stream.value({blockedUid})),
      ],
    );
    addTearDown(container.dispose);
    // Kept listened to: Riverpod pauses providers nobody listens to.
    container.listen(blockedIdsProvider, (_, _) {});
    await container.read(blockedIdsProvider.future);
    container.listen(commentsProvider(placeId), (_, _) {});

    final comments = await container.read(commentsProvider(placeId).future);
    expect(comments, isNotEmpty);
    expect(comments.map((c) => c.uid), isNot(contains(blockedUid)));
  });

  Future<void> openProfile(WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream<User?>.value(_User())),
          firestoreProvider.overrideWithValue(_Db({})),
        ],
        child: MaterialApp(
          theme: AppTheme.data(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(0.9)),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfileScreen(uid: 'sample-maya'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Block hides Follow and Message; Unblock brings them back', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Follow'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Block '), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Block'));
    await tester.pumpAndSettle();

    expect(find.text('You blocked this person.'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.text('Message'), findsNothing);

    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(find.text('Follow'), findsOneWidget);
  });

  testWidgets('Report asks why, then thanks', (tester) async {
    await openProfile(tester);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report account'));
    await tester.pumpAndSettle();
    expect(find.text('Why are you reporting this?'), findsOneWidget);
    await tester.tap(find.text('Spam'));
    await tester.pumpAndSettle();
    expect(
      find.text("Thanks for telling us. We'll review it."),
      findsOneWidget,
    );
    expect(find.text('Report account'), findsNothing);
  });
}

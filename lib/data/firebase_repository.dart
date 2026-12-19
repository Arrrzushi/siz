import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/chore_rota.dart';
import '../engine/invite_code.dart';
import '../models/models.dart';
import 'flat_repository.dart';
import 'local_repository.dart' show boxesFromFlatData, flatDataFromBoxes;

/// Project settings come from build flags. Nothing is checked in.
class FirebaseSettings {
  const FirebaseSettings();
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  /// Set to 127.0.0.1 to use the local emulators instead of a real project.
  static const emulator = String.fromEnvironment('FIREBASE_EMULATOR');

  static bool get complete =>
      apiKey != '' && appId != '' && projectId != '' && senderId != '';

  static FirebaseOptions get options => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: senderId,
    projectId: projectId,
    authDomain: authDomain == '' ? '$projectId.firebaseapp.com' : authDomain,
  );
}

/// The shared fridge. One document per flat, with a subcollection per [Box].
/// Everyone signs in anonymously; a flat's `memberUids` is the guest list
/// that firestore.rules checks.
class FirebaseRepository implements FlatRepository {
  FirebaseRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _given = firestore,
      _givenAuth = auth;

  static const _pref = 'siz.sharedFlat';

  final FirebaseFirestore? _given;
  final FirebaseAuth? _givenAuth;
  late FirebaseFirestore _db;
  late FirebaseAuth _auth;
  late String _uid;

  final _out = StreamController<FridgeState>.broadcast();
  FridgeState _state = const FridgeLoading();
  Future<void>? _started;
  final List<StreamSubscription<Object?>> _subs = [];

  String? _flatId;
  Json? _flat;
  final Map<Box, List<Json>> _boxes = {};
  bool _fromCache = true;
  Timer? _slow;

  @override
  bool get isShared => true;

  @override
  Stream<FridgeState> watch() async* {
    await (_started ??= _start());
    yield _state;
    yield* _out.stream;
  }

  void _set(FridgeState s) {
    _state = s;
    if (!_out.isClosed) _out.add(s);
  }

  Future<void> _start() async {
    try {
      if (_given == null) {
        if (!FirebaseSettings.complete) {
          _set(
            const FridgeFailed(
              'This copy was built for Firebase but without its project settings. '
              'The README lists the four build flags it needs.',
            ),
          );
          return;
        }
        await Firebase.initializeApp(options: FirebaseSettings.options);
        if (FirebaseSettings.emulator != '') {
          FirebaseFirestore.instance
              .useFirestoreEmulator(FirebaseSettings.emulator, 8089);
          await FirebaseAuth.instance
              .useAuthEmulator(FirebaseSettings.emulator, 9099);
        }
      }
      _db = _given ?? FirebaseFirestore.instance;
      _auth = _givenAuth ?? FirebaseAuth.instance;
      final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user!;
      _uid = user.uid;
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString(_pref);
      if (id == null) {
        _set(const FridgeEmpty());
      } else {
        _listenTo(id);
      }
    } on FirebaseException catch (e) {
      _set(FridgeFailed('Could not reach the shared fridge. ${_words(e)}'));
    }
  }

  DocumentReference<Json> _doc(String id) => _db.collection('flats').doc(id);

  CollectionReference<Json> _box(String flatId, Box b) =>
      _doc(flatId).collection(b.name);

  void _listenTo(String id) {
    _stop();
    _flatId = id;
    _set(const FridgeLoading());
    _slow = Timer(const Duration(seconds: 12), () {
      if (_state is FridgeLoading) {
        _set(
          const FridgeFailed(
            'The shared fridge is not answering. Check the connection and open SIZ again.',
          ),
        );
      }
    });
    void trouble(Object e) {
      if (e is FirebaseException && e.code == 'permission-denied') {
        _set(const FridgeFailed('You are not in this flat any more.'));
      } else {
        _set(const FridgeFailed('Lost the shared fridge. Open SIZ again to retry.'));
      }
    }

    _subs.add(
      _doc(id).snapshots(includeMetadataChanges: true).listen((s) {
        _fromCache = s.metadata.isFromCache;
        if (!s.exists) {
          if (!_fromCache) _set(const FridgeFailed('This flat no longer exists.'));
          return;
        }
        _flat = s.data();
        _emit();
      }, onError: trouble),
    );
    final since = addDays(dayOf(DateTime.now()), -effortWindowDays);
    for (final b in Box.values) {
      Query<Json> q = _box(id, b);
      if (b == Box.effort) {
        q = q.where('at', isGreaterThanOrEqualTo: since.toIso8601String());
      }
      _subs.add(
        q.snapshots().listen((s) {
          _boxes[b] = [for (final d in s.docs) d.data()];
          _emit();
        }, onError: trouble),
      );
    }
  }

  void _emit() {
    final flat = _flat;
    if (flat == null || _boxes.length < Box.values.length) return;
    _slow?.cancel();
    final data = flatDataFromBoxes(flat, _boxes);
    final me = data.flat.everyone.where((m) => m.uid == _uid).firstOrNull;
    if (me == null) {
      _set(const FridgeFailed('You are not in this flat any more.'));
      return;
    }
    _set(FridgeReady(data, me: me.id, offline: _fromCache));
  }

  void _stop() {
    _slow?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
    _boxes.clear();
    _flat = null;
    _flatId = null;
  }

  Future<void> _remember(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    id == null ? await prefs.remove(_pref) : await prefs.setString(_pref, id);
  }

  @override
  Future<void> create(FlatData data, {required String me}) => _guard(() async {
    final flat = data.flat.copyWith(
      everyone: [
        for (final m in data.flat.everyone) m.id == me ? m.copyWith(uid: _uid) : m,
      ],
    );
    await _doc(flat.id).set({
      ...flat.toJson(),
      'memberUids': [_uid],
      'createdBy': _uid,
    });
    final changes = [
      for (final b in boxesFromFlatData(data).entries)
        for (final e in b.value.entries) Put(b.key, e.key, e.value),
    ];
    if (changes.isNotEmpty) await _write(flat.id, changes);
    await _remember(flat.id);
    _listenTo(flat.id);
  });

  /// Sends only what changed, so two people editing different things at the
  /// same time, or someone joining meanwhile, do not undo each other.
  @override
  Future<void> saveFlat(Flat next) => _guard(() async {
    final old = Flat.fromJson(_flat!);
    final was = {for (final m in old.everyone) m.id: m.toJson()};
    final gone = [
      for (final m in next.everyone)
        if (m.gone && m.uid != null && !(old.mate(m.id).gone)) m.uid!,
    ];
    final fields = <String, Object?>{
      if (next.name != old.name) 'name': next.name,
      if (next.enamel != old.enamel) 'enamel': next.enamel,
      if (next.finish != old.finish) 'finish': next.finish,
      if (next.currency != old.currency) 'currency': next.currency.code,
      for (final m in next.everyone)
        if (was[m.id]?.toString() != m.toJson().toString()) 'members.${m.id}': m.toJson(),
      if (next.everyone.any((m) => !was.containsKey(m.id)))
        'order': FieldValue.arrayUnion([
          for (final m in next.everyone)
            if (!was.containsKey(m.id)) m.id,
        ]),
      if (gone.isNotEmpty) 'memberUids': FieldValue.arrayRemove(gone),
    };
    if (fields.isEmpty) return;
    await _soon(_doc(next.id).update(fields));
  });

  @override
  Future<void> commit(List<Change> changes) =>
      _guard(() => _write(_flatId!, changes));

  Future<void> _write(String flatId, List<Change> changes) async {
    if (changes.isEmpty) return;
    final batch = _db.batch();
    for (final c in changes) {
      final ref = _box(flatId, c.box).doc(c.id);
      switch (c) {
        case Put():
          batch.set(ref, c.json);
        case Drop():
          batch.delete(ref);
      }
    }
    await _soon(batch.commit());
  }

  /// Firestore shows a write locally at once but only completes it when the
  /// server agrees, which never happens offline. Wait long enough to hear a
  /// refusal, not for the train to leave the tunnel.
  Future<void> _soon(Future<void> write) => write.timeout(
    const Duration(seconds: 6),
    onTimeout: () {},
  );

  @override
  Future<void> switchMe(String memberId) async {}

  @override
  Future<String> createInvite(Flat flat) => _guard(() async {
    final code = newInviteCode();
    await _db.collection('invites').doc(code).set({
      'flatId': flat.id,
      'flatName': flat.name,
      'openSeats': {
        for (final m in flat.mates)
          if (m.uid == null) m.id: m.name,
      },
      'createdBy': _uid,
      'expiresAt': Timestamp.fromDate(DateTime.now().add(inviteLife)),
    });
    return code;
  });

  @override
  Future<InviteLook> lookUpInvite(String code) => _guard(() async {
    const no = RepositoryException(
      'That code does not open anything. It may have run out; ask for a new one.',
    );
    final DocumentSnapshot<Json> doc;
    try {
      doc = await _db.collection('invites').doc(code).get();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw no;
      rethrow;
    }
    final j = doc.data();
    if (j == null || (j['expiresAt'] as Timestamp).toDate().isBefore(DateTime.now())) {
      throw no;
    }
    return InviteLook(
      code: code,
      flatId: j['flatId'] as String,
      flatName: j['flatName'] as String,
      openSeats: Map<String, String>.from(j['openSeats'] as Map),
    );
  });

  @override
  Future<void> join(InviteLook look, {String? seatId, required String name}) =>
      _guard(() async {
        final id = seatId ?? _db.collection('flats').doc().id;
        try {
          await _doc(look.flatId).update({
            if (seatId != null)
              'members.$id.uid': _uid
            else ...{
              'members.$id': Flatmate(
                id: id,
                name: name,
                tint: turn(id),
                uid: _uid,
              ).toJson(),
              'order': FieldValue.arrayUnion([id]),
            },
            'memberUids': FieldValue.arrayUnion([_uid]),
            'joinedWith': look.code,
            'joinedAs': id,
          });
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied') {
            throw const RepositoryException(
              'The flat did not let you in. It may be full, the code may have run out, '
              'or someone has already taken that name.',
            );
          }
          rethrow;
        }
        await _remember(look.flatId);
        _listenTo(look.flatId);
      });

  static int turn(String id) => id.codeUnits.fold(0, (a, b) => a + b) % maxFlatmates;

  @override
  Future<void> leave() async {
    final id = _flatId;
    final flat = _flat;
    _stop();
    await _remember(null);
    _set(const FridgeEmpty());
    if (id == null || flat == null) return;
    final me = Flat.fromJson(flat).everyone.where((m) => m.uid == _uid).firstOrNull;
    if (me == null) return;
    await _soon(
      _doc(id).update({
        'members.${me.id}.uid': null,
        'memberUids': FieldValue.arrayRemove([_uid]),
      }),
    );
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseException catch (e) {
      throw RepositoryException(_words(e));
    }
  }

  String _words(FirebaseException e) => switch (e.code) {
    'permission-denied' => 'The shared fridge refused that change.',
    'unavailable' || 'network-request-failed' =>
      'There is no connection to the shared fridge right now.',
    'operation-not-allowed' || 'admin-restricted-operation' =>
      'Anonymous sign-in is not switched on in this Firebase project.',
    _ => 'Firebase said "${e.code}".',
  };

  @override
  Future<void> dispose() async {
    _stop();
    await _out.close();
  }
}

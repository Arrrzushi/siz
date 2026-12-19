import '../models/models.dart';

/// The collections that hang off a flat. Names double as Firestore paths.
enum Box { bills, payments, chores, effort, shopping, repeats, pins, door }

/// One write. A list of these is applied together or not at all.
sealed class Change {
  const Change(this.box, this.id);
  final Box box;
  final String id;
}

class Put extends Change {
  const Put(super.box, super.id, this.json);
  final Json json;
}

class Drop extends Change {
  const Drop(super.box, super.id);
}

/// What the app knows about the flat right now.
sealed class FridgeState {
  const FridgeState();
}

class FridgeLoading extends FridgeState {
  const FridgeLoading();
}

/// No flat on this device yet. Show the set-up screen.
class FridgeEmpty extends FridgeState {
  const FridgeEmpty();
}

class FridgeReady extends FridgeState {
  const FridgeReady(this.data, {required this.me, this.offline = false});
  final FlatData data;
  final String me;

  /// Showing the last synced copy. Changes are queued.
  final bool offline;
}

class FridgeFailed extends FridgeState {
  const FridgeFailed(this.message);
  final String message;
}

/// What a valid invite code reveals before joining.
class InviteLook {
  const InviteLook({
    required this.code,
    required this.flatId,
    required this.flatName,
    required this.openSeats,
  });
  final String code;
  final String flatId;
  final String flatName;

  /// Flatmates already named on the fridge but not signed in: id to name.
  final Map<String, String> openSeats;
}

class RepositoryException implements Exception {
  const RepositoryException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Where a flat lives. The app only ever talks to this.
abstract interface class FlatRepository {
  /// True when other phones can join and see changes.
  bool get isShared;

  Stream<FridgeState> watch();

  /// Creates the flat and everything in it, with [me] as this phone's person.
  Future<void> create(FlatData data, {required String me});

  Future<void> saveFlat(Flat flat);
  Future<void> commit(List<Change> changes);

  /// Who is holding this phone. Only meaningful when the flat is not shared.
  Future<void> switchMe(String memberId);

  /// A fresh code for this flat. Throws [RepositoryException] if not shared.
  Future<String> createInvite(Flat flat);
  Future<InviteLook> lookUpInvite(String code);

  /// Takes the named seat [seatId], or adds a new person called [name].
  Future<void> join(InviteLook look, {String? seatId, required String name});

  /// Forgets the flat on this phone.
  Future<void> leave();

  Future<void> dispose();
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/firebase_repository.dart';
import 'data/flat_repository.dart';
import 'data/local_repository.dart';
import 'data/sample_flat.dart';
import 'state/flat_store.dart';

/// `local` keeps the flat on this device. `firebase` shares it.
const String backend = String.fromEnvironment('BACKEND', defaultValue: 'local');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Release builds normally keep quiet about failed widgets. Say so instead.
  FlutterError.onError = (details) =>
      FlutterError.dumpErrorToConsole(details, forceReport: true);
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in const [
      ('Bagel Fat One', 'BagelFatOne'),
      ('Anek Latin', 'AnekLatin'),
      ('Anek Devanagari', 'AnekDevanagari'),
      ('Kalam', 'Kalam'),
      ('VT323', 'VT323'),
    ]) {
      yield LicenseEntryWithLineBreaks(
        [name],
        await rootBundle.loadString('assets/fonts/OFL-$file.txt'),
      );
    }
  });
  final FlatRepository home = backend == 'firebase'
      ? FirebaseRepository()
      : LocalRepository();
  final store = FlatStore(
    home: home,
    sampleRepository: () => LocalRepository(slot: 'sample'),
  );
  // Adding ?sample to the address opens the sample flat straight away.
  if (kIsWeb && Uri.base.queryParameters.containsKey('sample')) {
    await store.openSample(sampleFlat(store.now), me: sampleMe);
  }
  runApp(SizApp(store: store));
}

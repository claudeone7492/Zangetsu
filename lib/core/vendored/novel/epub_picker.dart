import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:get_it/get_it.dart';

import '../../app_mode.dart';

/// Whether this device can be asked for an EPUB file of the person's own.
/// Zangetsu ships Android phone/TV; a TV has no usable picker.
bool get canPickEpub {
  if (!Platform.isAndroid) return false;
  final mode = GetIt.instance.isRegistered<AppMode>()
      ? GetIt.instance<AppMode>()
      : null;
  return !(mode?.isTv ?? false);
}

/// The system's own document picker, through the app's existing file picker.
Future<String?> pickEpubFile() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['epub'],
  );
  return file?.path;
}

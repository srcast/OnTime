// a database file used only to export / import a backup -> depends on the platform
export 'native_backup_file.dart'
    if (dart.library.js_interop) 'web_backup_file.dart';

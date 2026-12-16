// where the database is stored -> depends on the platform
export 'native_connection.dart'
    if (dart.library.js_interop) 'web_connection.dart';

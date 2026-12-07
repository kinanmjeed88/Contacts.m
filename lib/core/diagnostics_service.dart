import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import 'constants.dart';

enum DiagnosticLevel { info, warning, error }

extension DiagnosticLevelLabel on DiagnosticLevel {
  String get labelAr {
    switch (this) {
      case DiagnosticLevel.info:
        return 'معلومة';
      case DiagnosticLevel.warning:
        return 'تحذير';
      case DiagnosticLevel.error:
        return 'خطأ';
    }
  }
}

/// Immutable diagnostic record kept in memory and optionally mirrored to disk.
class DiagnosticEntry {
  final DateTime timestamp;
  final DiagnosticLevel level;
  final String source;
  final String message;
  final String? stackTrace;

  const DiagnosticEntry({
    required this.timestamp,
    required this.level,
    required this.source,
    required this.message,
    this.stackTrace,
  });

  DiagnosticEntry copyWith({DateTime? timestamp}) => DiagnosticEntry(
        timestamp: timestamp ?? this.timestamp,
        level: level,
        source: source,
        message: message,
        stackTrace: stackTrace,
      );

  String format() {
    final stamp = timestamp.toIso8601String();
    final buffer = StringBuffer('[$stamp] [${level.name.toUpperCase()}] ')
      ..write('($source) $message');
    if (stackTrace != null && stackTrace!.trim().isNotEmpty) {
      buffer.write('\n$stackTrace');
    }
    return buffer.toString();
  }

  /// Parses a single-line header written by [format] (stack lines appended by
  /// the reader). Malformed lines are preserved as info entries.
  static DiagnosticEntry? tryParseHeader(String line, DateTime fallbackTime) {
    final match = RegExp(
      r'^\[([^\]]+)\] \[(INFO|WARNING|ERROR)\] \(([^)]*)\) (.*)$',
    ).firstMatch(line);
    if (match == null) return null;
    final level = DiagnosticLevel.values.firstWhere(
      (l) => l.name.toUpperCase() == match.group(2),
      orElse: () => DiagnosticLevel.info,
    );
    return DiagnosticEntry(
      timestamp: DateTime.tryParse(match.group(1) ?? '') ?? fallbackTime,
      level: level,
      source: match.group(3) ?? 'log',
      message: match.group(4) ?? '',
    );
  }
}

/// Signature for persisting formatted log text without coupling the core
/// service to a concrete repository (fully testable with an in-memory sink).
typedef DiagnosticLogSink = Future<void> Function(String text);
typedef DiagnosticLogReader = Future<String> Function();

/// Central diagnostic recorder for errors, warnings and key operations.
///
/// * Bounded in-memory ring buffer (default 300 entries).
/// * Best-effort rotating file sink (`logs/diagnostics.log`, max 256 KB).
/// * Never throws: diagnostics must not become a failure source themselves.
class DiagnosticsService extends ChangeNotifier {
  static final DiagnosticsService instance = DiagnosticsService._();

  final int maxEntries;
  final int maxPersistedChars;
  final ListQueue<DiagnosticEntry> _entries = ListQueue<DiagnosticEntry>();

  DiagnosticLogSink? _sink;
  DiagnosticLogReader? _reader;
  String? _boundFilePath;
  String _persistedBuffer = '';
  bool _writing = false;
  bool _writeQueued = false;

  FlutterExceptionHandler? _previousFlutterErrorHandler;
  bool Function(Object, StackTrace)? _previousPlatformErrorHandler;
  bool _globalHandlersInstalled = false;

  DiagnosticsService({
    this.maxEntries = 300,
    this.maxPersistedChars = 256 * 1024,
  });

  DiagnosticsService._() : this();

  List<DiagnosticEntry> get entries => List.unmodifiable(_entries.toList());
  int get errorCount =>
      _entries.where((e) => e.level == DiagnosticLevel.error).length;
  bool get globalHandlersInstalled => _globalHandlersInstalled;

  /// Binds file persistence under `<root>/logs/diagnostics.log`.
  void bindFileStore(Directory rootDir) {
    final file = File(p.join(rootDir.path, 'logs', 'diagnostics.log'));
    if (_boundFilePath == file.path) return;
    _boundFilePath = file.path;
    bindStore(
      reader: () async {
        try {
          if (!await file.exists()) return '';
          return file.readAsString();
        } catch (_) {
          return '';
        }
      },
      sink: (text) async {
        await file.parent.create(recursive: true);
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(text, flush: true);
        if (await file.exists()) await file.delete();
        await tmp.rename(file.path);
      },
    );
    unawaited(_hydrateFromDisk());
  }

  void bindStore({
    required DiagnosticLogReader reader,
    required DiagnosticLogSink sink,
  }) {
    _reader = reader;
    _sink = sink;
  }

  Future<void> _hydrateFromDisk() async {
    final reader = _reader;
    if (reader == null) return;
    try {
      final raw = await reader();
      if (!identical(_reader, reader)) return;
      if (raw.trim().isEmpty) return;
      _persistedBuffer = _tail(raw);
      final parsed = parseLogText(raw);
      var added = false;
      for (final entry in parsed) {
        if (!_entries.any(
          (e) =>
              e.timestamp == entry.timestamp &&
              e.message == entry.message &&
              e.source == entry.source,
        )) {
          _entries.addLast(entry);
          added = true;
          while (_entries.length > maxEntries) {
            _entries.removeFirst();
          }
        }
      }
      if (added) notifyListeners();
    } catch (_) {
      // Best-effort hydration only.
    }
  }

  /// Hooks Flutter framework errors and uncaught async platform errors while
  /// preserving any previously installed handlers (restored by [uninstall]).
  void installGlobalHandlers() {
    if (_globalHandlersInstalled) return;
    _globalHandlersInstalled = true;
    _previousFlutterErrorHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      record(
        level: DiagnosticLevel.error,
        source: details.library ?? 'flutter',
        message: details.exceptionAsString(),
        stackTrace: details.stack?.toString(),
      );
      _previousFlutterErrorHandler?.call(details);
    };

    final dispatcher = PlatformDispatcher.instance;
    _previousPlatformErrorHandler = dispatcher.onError;
    dispatcher.onError = (Object error, StackTrace stack) {
      record(
        level: DiagnosticLevel.error,
        source: 'platform',
        message: error.toString(),
        stackTrace: stack.toString(),
      );
      final previous = _previousPlatformErrorHandler;
      if (previous != null) return previous(error, stack);
      return true;
    };
  }

  void uninstallGlobalHandlers() {
    if (!_globalHandlersInstalled) return;
    FlutterError.onError = _previousFlutterErrorHandler;
    PlatformDispatcher.instance.onError = _previousPlatformErrorHandler;
    _previousFlutterErrorHandler = null;
    _previousPlatformErrorHandler = null;
    _globalHandlersInstalled = false;
  }

  void info(String source, String message) => record(
        level: DiagnosticLevel.info,
        source: source,
        message: message,
      );

  void warning(String source, String message) => record(
        level: DiagnosticLevel.warning,
        source: source,
        message: message,
      );

  void captureError(
    String source,
    Object error, [
    StackTrace? stackTrace,
  ]) =>
      record(
        level: DiagnosticLevel.error,
        source: source,
        message: error.toString(),
        stackTrace: (stackTrace ?? StackTrace.current).toString(),
      );

  void record({
    required DiagnosticLevel level,
    required String source,
    required String message,
    String? stackTrace,
    DateTime? timestamp,
  }) {
    try {
      final entry = DiagnosticEntry(
        timestamp: timestamp ?? DateTime.now(),
        level: level,
        source: source,
        message: message,
        stackTrace: stackTrace,
      );
      _entries.addLast(entry);
      while (_entries.length > maxEntries) {
        _entries.removeFirst();
      }
      if (level != DiagnosticLevel.info || _sink != null) {
        _persistedBuffer = _tail('$_persistedBuffer${entry.format()}\n');
        _scheduleFlush();
      }
      notifyListeners();
    } catch (_) {
      // Swallow any formatting/listener failure.
    }
  }

  String _tail(String text) {
    if (text.length <= maxPersistedChars) return text;
    var start = text.length - maxPersistedChars;
    final nextNewline = text.indexOf('\n', start);
    if (nextNewline > 0 && nextNewline < text.length - 1) {
      start = nextNewline + 1;
    }
    return text.substring(start);
  }

  void _scheduleFlush() {
    if (_sink == null) return;
    if (_writing) {
      _writeQueued = true;
      return;
    }
    _writing = true;
    unawaited(_flushLoop());
  }

  Future<void> _flushLoop() async {
    try {
      do {
        _writeQueued = false;
        final snapshot = _persistedBuffer;
        await _sink?.call(snapshot);
      } while (_writeQueued);
    } catch (_) {
      // Disk full / read-only storage must never crash the app.
    } finally {
      _writing = false;
    }
  }

  Future<String> readPersistedText() async {
    try {
      final disk = await _reader?.call() ?? '';
      if (disk.length >= _persistedBuffer.length) return disk;
    } catch (_) {}
    return _persistedBuffer;
  }

  /// Builds a standalone diagnostic report suitable for sharing with support.
  Future<String> buildReport({bool includePersisted = true}) async {
    final buffer = StringBuffer()
      ..writeln('=== تقرير تشخيص استوديو الكتب الرسمية ===')
      ..writeln('الإصدار: ${AppConstants.version}')
      ..writeln('معرّف التطبيق: ${AppConstants.applicationId}')
      ..writeln('تاريخ التقرير: ${DateTime.now().toIso8601String()}')
      ..writeln('نظام التشغيل: ${Platform.operatingSystem} '
          '${Platform.operatingSystemVersion}')
      ..writeln('وضع البناء: ${kReleaseMode ? 'release' : 'debug/profile'}')
      ..writeln('عدد السجلات في الذاكرة: ${_entries.length} '
          '(الأخطاء: $errorCount)')
      ..writeln('=' * 44);
    if (includePersisted) {
      final persisted = await readPersistedText();
      buffer.write(persisted.trim().isEmpty ? persisted : '$persisted\n');
    } else {
      for (final e in _entries) {
        buffer.writeln(e.format());
      }
    }
    return buffer.toString();
  }

  Future<void> clear() async {
    _entries.clear();
    _persistedBuffer = '';
    try {
      await _sink?.call('');
    } catch (_) {}
    notifyListeners();
  }

  static List<DiagnosticEntry> parseLogText(String raw) {
    final result = <DiagnosticEntry>[];
    DiagnosticEntry? current;
    final stackBuffer = StringBuffer();
    void flushCurrent() {
      if (current == null) return;
      final stack = stackBuffer.toString().trim();
      result.add(
        DiagnosticEntry(
          timestamp: current!.timestamp,
          level: current!.level,
          source: current!.source,
          message: current!.message,
          stackTrace: stack.isEmpty ? null : stack,
        ),
      );
      current = null;
      stackBuffer.clear();
    }

    for (final line in raw.split('\n')) {
      final header = DiagnosticEntry.tryParseHeader(line, DateTime.now());
      if (header != null) {
        flushCurrent();
        current = header;
      } else if (current != null && line.trim().isNotEmpty) {
        stackBuffer.writeln(line);
      }
    }
    flushCurrent();
    return result;
  }

  /// Resets singleton state between tests.
  @visibleForTesting
  void debugReset() {
    uninstallGlobalHandlers();
    _entries.clear();
    _persistedBuffer = '';
    _sink = null;
    _reader = null;
    _boundFilePath = null;
    _writing = false;
    _writeQueued = false;
  }
}

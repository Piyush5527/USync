import 'dart:async';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/event.dart';
import '../domain/event_repository.dart';
import 'event_local_data_source.dart';
import 'event_mapper.dart';

class EventRepositoryImpl implements EventRepository {
  EventRepositoryImpl(this._source, this._logger);

  final EventLocalDataSource _source;
  final AppLogger _logger;
  final _cache = <String, List<Event>>{};
  final _changes = StreamController<String>.broadcast();

  @override
  Stream<List<Event>> watchEvents(String uid) {
    late final StreamController<List<Event>> controller;
    StreamSubscription<String>? sub;
    controller = StreamController<List<Event>>(
      onListen: () async {
        sub = _changes.stream
            .where((changed) => changed == uid)
            .listen((_) => controller.add(_visible(uid)));
        try {
          await _load(uid);
          controller.add(_visible(uid));
        } on Object catch (e, s) {
          _logger.error('events.load_failed', e, s);
          controller.addError(e is Failure ? e : const StorageFailure(), s);
        }
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<List<Event>> allEvents(String uid) async => [...await _load(uid)];

  @override
  Future<void> save(String uid, Event event) async {
    final current = await _load(uid);
    final next = [
      for (final e in current)
        if (e.id != event.id) e,
      event,
    ];
    await _persist(uid, next);
  }

  @override
  Future<void> delete(String uid, String eventId, DateTime at) async {
    final current = await _load(uid);
    final index = current.indexWhere((e) => e.id == eventId);
    if (index < 0) throw const NotFoundFailure();
    final next = [...current]..[index] = current[index].markDeleted(at);
    await _persist(uid, next);
  }

  Future<List<Event>> _load(String uid) async {
    final cached = _cache[uid];
    if (cached != null) return cached;
    final events = <Event>[];
    var skipped = 0;
    for (final json in await _source.readAll(uid)) {
      try {
        events.add(EventMapper.fromJson(json));
      } on Object {
        skipped++;
      }
    }
    if (skipped > 0) _logger.info('events.skipped_malformed_records=$skipped');
    return _cache[uid] = events;
  }

  Future<void> _persist(String uid, List<Event> events) async {
    await _source.writeAll(uid, events.map(EventMapper.toJson).toList());
    _cache[uid] = events;
    _changes.add(uid);
  }

  List<Event> _visible(String uid) => [
        for (final e in _cache[uid] ?? const <Event>[])
          if (!e.isDeleted) e
      ];
}

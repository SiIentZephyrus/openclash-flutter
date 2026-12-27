/// Keeps ended connections searchable without changing the live connection list.
class ConnectionHistory {
  ConnectionHistory({this.maxEnded = 2000}) : assert(maxEnded >= 0);

  static const retention = Duration(minutes: 5);
  final int maxEnded;
  final _records = <String, _Record>{};
  Set<String> _active = {};
  bool isActive(Object? id) => _active.contains(id);
  final _ended = <String>{};

  List<Map<String, dynamic>> get connections =>
      _records.values.map((record) => record.data).toList();

  Duration? endedAt(String id) => _records[id]?.endedAt;

  /// Only use [takeOwnership] for decoded frames that are never edited in place.
  void update(
    List<Map<String, dynamic>> connections, {
    required Duration now,
    bool takeOwnership = false,
  }) {
    prune(now);
    final active = <String>{};
    for (final item in connections) {
      final id = item['id'];
      if (id is! String || id.isEmpty || !active.add(id)) continue;
      // Replacing a value preserves its position as counters and metadata change.
      final data = takeOwnership ? item : Map<String, dynamic>.of(item);
      final record = _records[id];
      if (record == null) {
        _records[id] = _Record(data);
      } else {
        record.data = data;
        if (record.endedAt != null) {
          record.endedAt = null;
          _ended.remove(id);
        }
      }
    }
    for (final id in _active) {
      if (!active.contains(id)) {
        _ended.add(id);
        _records[id]!.endedAt = now;
      }
    }
    _active = active;
    while (_ended.length > maxEnded) {
      _removeOldest();
    }
  }

  bool prune(Duration now) {
    final before = _ended.length;
    while (_ended.isNotEmpty &&
        now - _records[_ended.first]!.endedAt! >= retention) {
      _removeOldest();
    }
    return before != _ended.length;
  }

  void _removeOldest() {
    final id = _ended.first;
    _ended.remove(id);
    _records.remove(id);
  }

  void clear() {
    _active.clear();
    _records.clear();
    _ended.clear();
  }
}

class _Record {
  _Record(this.data);
  Map<String, dynamic> data;
  Duration? endedAt;
}

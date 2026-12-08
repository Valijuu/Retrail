import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../history/history_filter.dart';

/// A filter the statistics screen hands to the shell: the shell applies it to
/// History, shows the list view, switches to the History tab and clears this
/// (#198).
final historyFilterRequestProvider =
    NotifierProvider<HistoryFilterRequest, HistoryFilter?>(
      HistoryFilterRequest.new,
    );

class HistoryFilterRequest extends Notifier<HistoryFilter?> {
  @override
  HistoryFilter? build() => null;

  void request(HistoryFilter filter) => state = filter;

  void clear() => state = null;
}

import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '../../data/models/conversation.model.dart';
import '../../data/repositories/conversation.repository.dart';

typedef ConversationsState = PaginatedState<ConversationModel, Null>;

/// A conversation changed on the server; `null` after a (re)connect.
final class ConversationChanged extends PaginationEvent {
  const ConversationChanged(this.conversationId);

  final String? conversationId;

  @override
  List<Object?> get props => [conversationId];
}

/// The chat list: paginated, searchable by the other party's name, and kept up
/// to date without a loading state.
class ConversationsBloc extends PaginatedBloc<ConversationModel, Null> {
  ConversationsBloc(this._repository, {super.pageSize})
    : super(initialFilters: null) {
    on<ConversationChanged>(_onChanged, transformer: sequential());
    _changes = _repository.watchChanges().listen(
      (id) => add(ConversationChanged(id)),
    );
  }

  final ConversationRepository _repository;
  late final StreamSubscription<String?> _changes;

  @override
  Future<({List<ConversationModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required Null filters,
    required String search,
  }) {
    return _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      search: search.isEmpty ? null : search,
    );
  }

  Future<void> _onChanged(
    ConversationChanged event,
    Emitter<ConversationsState> emit,
  ) async {
    // The first load, still running, brings the latest rows itself.
    if (!state.pagination.status.isSuccess) return;
    final id = event.conversationId;
    try {
      if (id == null) {
        final search = state.search;
        final result = await asyncHandler(
          () => fetchPage(
            page: 1,
            pageSize: state.pagination.pageSize,
            filters: null,
            search: search,
          ),
        );
        if (search != state.search) return;
        _upsert(result.data, emit, total: result.total);
      } else {
        final changed = await asyncHandler(() => _repository.getDetails(id));
        _upsert([changed], emit);
      }
    } on ApiException catch (e) {
      // The list on screen stays; the next change or a refresh catches up.
      AppLogger.w(
        'Failed to update the chat list: ${e.message}',
        tag: 'ConversationsBloc',
      );
    }
  }

  void _upsert(
    List<ConversationModel> changed,
    Emitter<ConversationsState> emit, {
    int? total,
  }) {
    final items = {for (final item in state.pagination.items) item.id: item};
    var added = 0;
    var removed = 0;
    for (final conversation in changed) {
      // Its last message was deleted: the list only shows chats with messages.
      if (conversation.lastMessageAt == null) {
        if (items.remove(conversation.id) != null) removed++;
        continue;
      }
      final isKnown = items.containsKey(conversation.id);
      // A search result set only changes the rows it already has.
      if (!isKnown && state.search.isNotEmpty) continue;
      if (!isKnown) added++;
      items[conversation.id] = conversation;
    }
    final sorted = items.values.toList()
      ..sort((a, b) => b.lastMessageAt!.compareTo(a.lastMessageAt!));
    emit(
      state.copyWith(
        pagination: state.pagination.copyWith(
          items: sorted,
          total: total ?? state.pagination.total + added - removed,
        ),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes.cancel();
    return super.close();
  }
}

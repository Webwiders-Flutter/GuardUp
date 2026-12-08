import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/core/extensions/number.extension.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/auth/auth.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/conversations/conversations_bloc.dart';
import '../../data/models/chat_args.model.dart';
import '../../data/models/conversation.model.dart';
import '../widgets/conversation_card.widget.dart';
import 'chat.screen.dart';

/// The signed-in user's chats, for every role.
class ConversationsScreen extends StatelessWidget {
  static const route = '/chat';

  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.select((AuthBloc b) => b.state.user?.id) ?? '';

    // Keyed by user so another account never sees this list.
    return BlocProvider(
      key: ValueKey(userId),
      create: (_) =>
          sl<ConversationsBloc>()..add(const PaginationLoadRequested()),
      child: _ConversationsView(userId: userId),
    );
  }
}

class _ConversationsView extends StatefulWidget {
  const _ConversationsView({required this.userId});

  final String userId;

  @override
  State<_ConversationsView> createState() => _ConversationsViewState();
}

class _ConversationsViewState extends State<_ConversationsView> {
  final _searchController = TextEditingController();
  late final PaginationController<ConversationModel> _paginationController;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<ConversationsBloc>();
    _paginationController = PaginationController<ConversationModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final term = _searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      final bloc = context.read<ConversationsBloc>();
      // The controller also notifies when only the cursor moves.
      if (term != bloc.state.search) bloc.add(PaginationSearchChanged(term));
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _paginationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ConversationsBloc, ConversationsState>(
      listener: (_, state) =>
          _paginationController.updateState(state.pagination),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSpacing.xl.h,
              Padding(
                padding: context.horizontalEdgeInsets,
                child: AppTextField.search(
                  controller: _searchController,
                  size: AppInputSize.small,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchConversationsHint,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.xl.toBorderRadius,
                      borderSide: BorderSide(
                        color: context.colors.outlineVariant,
                      ),
                    ),
                    fillColor: context.colors.onPrimary,
                  ),
                  style: TextStyle(color: context.colors.onSurface),
                ),
              ),
              AppSpacing.xxl.h,
              Expanded(
                child: AppPagination<ConversationModel>.list(
                  controller: _paginationController,
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.md.bPadding,
                  separatorBuilder: (_, _) => AppSpacing.md.h,
                  emptyBuilder: (context) => AppStateView(
                    message: context.l10n.noConversationsFound,
                    icon: Icons.chat_bubble_outline_rounded,
                  ),
                  itemBuilder: (context, conversation, _) => ConversationCard(
                    conversation: conversation,
                    userId: widget.userId,
                    onTap: () => context.push(
                      ChatScreen.route,
                      extra: ChatArgs.conversation(conversation.id),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

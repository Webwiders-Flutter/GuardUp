import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/functionalities/device_location/device_location.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/booking_tracking/booking_tracking_cubit.dart';
import '../../data/models/booking.model.dart';
import '../models/tracked_point.dart';
import '../widgets/tracking_marker.widget.dart';

/// Live map of a booking's guards (from their `booking_location_shares` rows,
/// streamed) and the customer's own position. Leaving the screen stops the
/// stream.
class BookingTrackingScreen extends StatelessWidget {
  static const route = '/booking-tracking/:id';
  static String routeFor(String id) => '/booking-tracking/$id';

  const BookingTrackingScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<BookingTrackingCubit>()..start(bookingId),
      child: _TrackingView(bookingId: bookingId),
    );
  }
}

class _TrackingView extends StatefulWidget {
  const _TrackingView({required this.bookingId});

  final String bookingId;

  @override
  State<_TrackingView> createState() => _TrackingViewState();
}

class _TrackingViewState extends State<_TrackingView> {
  @override
  void initState() {
    super.initState();
    // The customer's own marker; resolves from cache when already known.
    context.read<DeviceLocationCubit>().resolve();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.transparent,
      appBar: AppAppBar.transparent(
        title: context.l10n.trackingTitle,
        fontSize: 14,
        showBackIcon: true,
        alignTitle: AlignTitle.right,
        onBackTap: () {
          if (context.canPop()) {
            context.pop();
          } else {
            Navigator.of(context).maybePop();
          }
        },
      ),
      body: BlocBuilder<BookingTrackingCubit, BookingTrackingState>(
        builder: (context, state) {
          final booking = state.booking;
          if (booking.isFailure) {
            return AppStateView.error(
              message: context.apiErrorText(
                booking.errorOrNull,
                fallback: booking.errorMessageOrNull,
              ),
              actionText: context.l10n.retry,
              onAction: () =>
                  context.read<BookingTrackingCubit>().start(widget.bookingId),
            );
          }
          final data = booking.dataOrNull;
          if (data == null) return const AppStateView.loading();
          return _TrackingMap(booking: data, state: state);
        },
      ),
    );
  }
}

class _TrackingMap extends StatefulWidget {
  const _TrackingMap({required this.booking, required this.state});

  final BookingModel booking;
  final BookingTrackingState state;

  @override
  State<_TrackingMap> createState() => _TrackingMapState();
}

class _TrackingMapState extends State<_TrackingMap> {
  final _controller = MapController();
  final _selectedId = ValueNotifier<String?>(null);
  bool _ready = false;
  bool _fitted = false;

  @override
  void dispose() {
    _selectedId.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _fit(List<TrackedPoint> points) {
    if (!_ready || points.isEmpty) return;
    _fitted = true;
    if (points.length == 1) {
      _controller.move(points.first.position, 16);
      return;
    }
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([for (final p in points) p.position]),
        padding: AppSpacing.xxl.allPadding,
        maxZoom: 17,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final device = context.watch<DeviceLocationCubit>().state.status.dataOrNull;
    final points = TrackedPoint.collect(
      booking: widget.booking,
      shares: widget.state.shares,
      customerPoint: device?.point,
      customerUpdatedAt: device?.resolvedAt,
    );
    final guardPoints = points.where((p) => !p.isCustomer);

    if (!_fitted && points.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fit(points));
    }

    final booking = widget.booking;
    final hasBookingPlace =
        booking.latitude != null && booking.longitude != null;
    final center = hasBookingPlace
        ? LatLng(booking.latitude!, booking.longitude!)
        : const LatLng(20, 0);

    return Stack(
      children: [
        ValueListenableBuilder<String?>(
          valueListenable: _selectedId,
          builder: (context, selectedId, _) {
            // The selected marker is drawn last, so its bubble is on top.
            final ordered = [
              ...points.where((p) => p.id != selectedId),
              ...points.where((p) => p.id == selectedId),
            ];
            return FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: center,
                initialZoom: hasBookingPlace ? 14 : 2,
                onMapReady: () {
                  _ready = true;
                  _fit(points);
                },
                onTap: (_, _) => _selectedId.value = null,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.webwiders.guardup',
                ),
                MarkerLayer(
                  markers: [
                    for (final p in ordered)
                      Marker(
                        point: p.position,
                        width: TrackingMarker.size,
                        height: TrackingMarker.size,
                        child: TrackingMarker(
                          point: p,
                          selected: p.id == selectedId,
                          onTap: () => _selectedId.value = p.id,
                        ),
                      ),
                  ],
                ),
                SimpleAttributionLayer(
                  builder: (_) => const Text('© OpenStreetMap contributors'),
                ),
              ],
            );
          },
        ),
        if (guardPoints.isEmpty)
          Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.xl,
            child: QuickContainer(
              p: AppSpacing.md,
              radius: AppRadius.lg,
              color: context.colors.surface,
              borderColor: context.colors.primary.withValues(alpha: 0.4),
              borderWidth: 1,
              child: Row(
                children: [
                  Icon(
                    Icons.hourglass_empty_rounded,
                    size: AppSizes.iconMd,
                    color: context.colors.primary,
                  ),
                  AppSpacing.md.w,
                  Expanded(
                    child: Text(
                      context.l10n.trackingWaiting,
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (points.isNotEmpty)
          Positioned(
            right: AppSpacing.lg,
            top: AppSpacing.lg,
            child: FloatingActionButton.small(
              heroTag: null,
              tooltip: context.l10n.trackingShowAll,
              backgroundColor: context.colors.surface,
              foregroundColor: context.colors.primary,
              onPressed: () => _fit(points),
              child: const Icon(Icons.center_focus_strong_rounded),
            ),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/misc/app_logo.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../data/models/location_view_info.model.dart';

/// Full-page map of the sharing guards, with a card listing them. It frames
/// everyone once; after that the visitor's own pan and zoom are kept.
class LocationViewMap extends StatefulWidget {
  const LocationViewMap({
    super.key,
    required this.guards,
    required this.offline,
  });

  final List<ViewedGuard> guards;

  /// The last refresh failed: the positions shown may be old.
  final bool offline;

  @override
  State<LocationViewMap> createState() => _LocationViewMapState();
}

class _LocationViewMapState extends State<LocationViewMap> {
  static const double _markerSize = 48;
  static const double _cardWidth = 440;
  static const double _guardZoom = 16;

  final _controller = MapController();
  bool _ready = false;
  bool _fitted = false;

  List<LatLng> get _positions => [
    for (final guard in widget.guards) ?_positionOf(guard),
  ];

  static LatLng? _positionOf(ViewedGuard guard) {
    final lat = guard.lat;
    final lng = guard.lng;
    return lat == null || lng == null ? null : LatLng(lat, lng);
  }

  @override
  void didUpdateWidget(LocationViewMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The first position can arrive after the map was opened.
    if (!_fitted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fit());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _fit() {
    final positions = _positions;
    if (!mounted || !_ready || positions.isEmpty) return;
    _fitted = true;
    if (positions.length == 1) {
      _controller.move(positions.first, _guardZoom);
      return;
    }
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(positions),
        padding: (AppSpacing.xxxl * 2).allPadding,
        maxZoom: _guardZoom,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasPositions = _positions.isNotEmpty;

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: const LatLng(20, 0),
            initialZoom: 2,
            onMapReady: () {
              _ready = true;
              _fit();
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.webwiders.guardup',
            ),
            MarkerLayer(
              markers: [
                for (final guard in widget.guards)
                  if (_positionOf(guard) case final position?)
                    Marker(
                      point: position,
                      width: _markerSize,
                      height: _markerSize,
                      child: Tooltip(
                        message: guard.name,
                        triggerMode: TooltipTriggerMode.tap,
                        child: QuickContainer(
                          shape: QuickContainerShape.circle,
                          color: colors.surface,
                          borderColor: colors.primary,
                          borderWidth: 3,
                          child: _GuardPhoto(url: guard.photoUrl),
                        ),
                      ),
                    ),
              ],
            ),
            SimpleAttributionLayer(
              builder: (_) => const Text('© OpenStreetMap contributors'),
            ),
          ],
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: AppSpacing.lg.allPadding,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _cardWidth),
                child: QuickContainer(
                  p: AppSpacing.lg,
                  radius: AppRadius.lg,
                  color: colors.surface,
                  borderColor: colors.borderLight,
                  borderWidth: 1,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppLogo(size: 32),
                          AppSpacing.md.w,
                          Expanded(
                            child: Text(
                              context.l10n.locationViewTitle,
                              style: context.textTheme.titleMedium
                                  ?.bold()
                                  .colour(colors.onSurface),
                            ),
                          ),
                          if (hasPositions)
                            IconButton(
                              tooltip: context.l10n.locationViewShowAll,
                              color: colors.primary,
                              onPressed: _fit,
                              icon: const Icon(
                                Icons.center_focus_strong_rounded,
                              ),
                            ),
                        ],
                      ),
                      for (final guard in widget.guards) ...[
                        AppSpacing.md.h,
                        _GuardRow(guard: guard, position: _positionOf(guard)),
                      ],
                      if (widget.offline) ...[
                        AppSpacing.md.h,
                        Text(
                          context.l10n.locationViewOffline,
                          style: context.textTheme.bodySmall?.colour(
                            colors.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The guard's photo; a faded GuardUp shield without one, while it loads and
/// when it cannot be loaded.
class _GuardPhoto extends StatelessWidget {
  const _GuardPhoto({required this.url});

  static const double _logoOpacity = 0.7;

  final String? url;

  @override
  Widget build(BuildContext context) {
    // An image, not an icon: a browser that still has the icon font of an
    // older release would show an empty circle.
    final logo = Opacity(
      opacity: _logoOpacity,
      child: Padding(padding: AppSpacing.xs.allPadding, child: const AppLogo()),
    );
    final photo = url?.trim() ?? '';
    if (photo.isEmpty) return logo;
    return AppImage.network(
      imageUrl: photo,
      shape: BoxShape.circle,
      placeholder: logo,
      errorWidget: logo,
    );
  }
}

class _GuardRow extends StatelessWidget {
  const _GuardRow({required this.guard, required this.position});

  final ViewedGuard guard;
  final LatLng? position;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final updatedAt = guard.updatedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          guard.name.isEmpty ? context.l10n.locationViewGuard : guard.name,
          style: context.textTheme.bodyMedium?.semiBold().colour(
            colors.onSurface,
          ),
        ),
        Text(
          position == null || updatedAt == null
              ? context.l10n.locationViewWaiting
              : context.l10n.locationViewUpdated(updatedAt.timeAgo),
          style: context.textTheme.bodySmall?.colour(colors.onSurfaceSecondary),
        ),
      ],
    );
  }
}

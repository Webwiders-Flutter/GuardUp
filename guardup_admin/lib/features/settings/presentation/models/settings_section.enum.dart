import 'package:flutter/material.dart';

/// Sections of the Admin Settings screen, in tab order. Each section covers
/// one topic.
enum SettingsSection {
  overview(
    label: 'Overview',
    description: 'Snapshot of every setting',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard_rounded,
  ),
  fees(
    label: 'Fees & Taxes',
    description:
        'Registration fees, ads, hourly rate limits, commission and tax',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments_rounded,
  ),
  bookings(
    label: 'Bookings',
    description: 'Booking hours, default shift and pending booking reminder',
    icon: Icons.event_note_outlined,
    selectedIcon: Icons.event_note_rounded,
  ),
  documents(
    label: 'Documents',
    description: 'Document expiry reminders',
    icon: Icons.description_outlined,
    selectedIcon: Icons.description_rounded,
  ),
  maintenance(
    label: 'Maintenance',
    description: 'Maintenance mode and its message',
    icon: Icons.construction_outlined,
    selectedIcon: Icons.construction_rounded,
  ),
  mobileApps(
    label: 'Mobile Apps',
    description: 'iOS and Android versions, force update and store links',
    icon: Icons.system_update_alt_rounded,
    selectedIcon: Icons.system_update_rounded,
  ),
  support(
    label: 'Support',
    description: 'Support email, phone, WhatsApp and hours',
    icon: Icons.support_agent_outlined,
    selectedIcon: Icons.support_agent_rounded,
  );

  final String label;
  final String description;
  final IconData icon;
  final IconData selectedIcon;

  const SettingsSection({
    required this.label,
    required this.description,
    required this.icon,
    required this.selectedIcon,
  });
}

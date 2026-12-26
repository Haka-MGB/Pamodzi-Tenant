import 'package:flutter/material.dart';
import '../models/models.dart';
import '../widgets/common.dart';

// The backend has no tenant notifications yet, so nothing is requested or invented.
List<Widget> alerts() => const [EmptyState(Icons.notifications_off, 'Notifications are not available yet.')];

List<Widget> profile(Profile account, Tenant t, VoidCallback onConnections, VoidCallback onSignOut) => [
      const ListTile(title: Text('My account')),
      InfoRow('Name', account.name),
      InfoRow('Email', account.email),
      InfoRow('Phone', account.phone),
      const Divider(),
      const ListTile(title: Text('This tenancy')),
      InfoRow('Name on record', t.name),
      InfoRow('Property', t.property),
      InfoRow('Unit', t.unit),
      InfoRow('Monthly rent', kwacha(t.rent)),
      InfoRow('Lease start', t.leaseStart),
      InfoRow('Lease end', t.leaseEnd),
      const Text('To change tenancy details, contact your landlord.'),
      const SizedBox(height: 16),
      FilledButton.tonal(onPressed: onConnections, child: const Text('My landlords / add a code')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: onSignOut, child: const Text('Sign out')),
    ];

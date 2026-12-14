import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';
import '../auth/login_screen.dart';
import '../enquiries/size_enquiries_screen.dart';
import '../orders/orders_list_screen.dart';
import '../products/product_list_screen.dart';
import '../returns/returns_screen.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  int _tabIndex = 0;

  static const List<String> _titles = <String>[
    'Orders',
    'Returns',
    'Catalog',
    'Size Enquiries',
  ];

  Future<void> _logout() async {
    await ref.read(tokenStorageProvider).clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tabIndex]),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sign out',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: const <Widget>[
          OrdersListScreen(),
          ReturnsScreen(),
          ProductListScreen(),
          SizeEnquiriesScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        // Four tabs: fixed keeps every label visible.
        type: BottomNavigationBarType.fixed,
        onTap: (int idx) => setState(() => _tabIndex = idx),
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_return_outlined),
            label: 'Returns',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.checkroom_outlined),
            label: 'Catalog',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.straighten_outlined),
            label: 'Enquiries',
          ),
        ],
      ),
    );
  }
}

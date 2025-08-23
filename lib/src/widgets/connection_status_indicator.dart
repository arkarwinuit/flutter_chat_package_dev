import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/connection_status_provider.dart';

class ConnectionStatusIndicator extends StatefulWidget {
  const ConnectionStatusIndicator({super.key});

  @override
  State<ConnectionStatusIndicator> createState() => _ConnectionStatusIndicatorState();
}

class _ConnectionStatusIndicatorState extends State<ConnectionStatusIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _tooltipController;

  @override
  void initState() {
    super.initState();
    _tooltipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
  }

  @override
  void dispose() {
    _tooltipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectionStatusProvider>(
      builder: (context, statusProvider, _) {
        return Tooltip(
          message: _getStatusMessage(statusProvider.status),
          // Provide our own controller to prevent multiple tickers
          preferBelow: false,
          verticalOffset: 40,
          child: Container(
            padding: const EdgeInsets.all(8.0),
            child: _buildStatusIcon(statusProvider.status),
          ),
        );
      },
    );
  }

  Widget _buildStatusIcon(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.connected:
        return const Icon(Icons.cloud_done, color: Colors.green);
      case ConnectionStatus.connecting:
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
          ),
        );
      case ConnectionStatus.reconnecting:
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
          ),
        );
      case ConnectionStatus.disconnected:
        return const Icon(Icons.cloud_off, color: Colors.red);
      case ConnectionStatus.error:
        return const Icon(Icons.error_outline, color: Colors.red);
    }
  }

  String _getStatusMessage(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.connected:
        return 'Connected to chat server';
      case ConnectionStatus.connecting:
        return 'Connecting to chat server...';
      case ConnectionStatus.reconnecting:
        return 'Reconnecting to chat server...';
      case ConnectionStatus.disconnected:
        return 'Disconnected from chat server';
      case ConnectionStatus.error:
        return 'Connection error. Please try again.';
    }
  }
}

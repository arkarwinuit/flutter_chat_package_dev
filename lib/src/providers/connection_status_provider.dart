import 'dart:async';
import 'package:flutter/material.dart';

enum ConnectionStatus {
  connecting,
  connected,
  disconnected,
  reconnecting,
  error,
}

class ConnectionStatusProvider with ChangeNotifier {
  ConnectionStatus _status = ConnectionStatus.connecting;
  bool _disposed = false;
  
  ConnectionStatus get status => _status;
  
  ConnectionStatusProvider() {
    // Initialize with a small delay to ensure proper widget tree setup
    Future.microtask(() => _init());
  }
  
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _init() {
    // Initial state
    if (_disposed) return;
    _status = ConnectionStatus.connecting;
    notifyListeners();
  }
  
  void setConnecting() {
    if (_disposed) return;
    _status = ConnectionStatus.connecting;
    notifyListeners();
  }
  
  void setConnected() {
    if (_disposed) return;
    _status = ConnectionStatus.connected;
    notifyListeners();
  }
  
  void setDisconnected() {
    if (_disposed) return;
    _status = ConnectionStatus.disconnected;
    notifyListeners();
  }
  
  void setReconnecting() {
    if (_disposed) return;
    _status = ConnectionStatus.reconnecting;
    notifyListeners();
  }
  
  void setError() {
    if (_disposed) return;
    _status = ConnectionStatus.error;
    notifyListeners();
  }
}

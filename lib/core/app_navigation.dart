import 'package:flutter/widgets.dart';

/// Navigator global milik `MaterialApp`.
///
/// Overlay yang hidup di atas Navigator (mis. `DoAlertHost`) memakai ini untuk
/// membuka layar, contohnya detail rute setelah supir menerima DO.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
import 'package:flutter/material.dart';

// one observer for the whole app, so list screens can reload on didPopNext.
// awaiting Navigator.push does not work for that: the next button replaces
// the puzzle route, which completes the awaited future early
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

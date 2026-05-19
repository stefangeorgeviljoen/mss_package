import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart';

part 'src/app/multi_screen_share_app.dart';
part 'src/pages/host_page.dart';
part 'src/pages/client_page.dart';
part 'src/widgets/screen_share_widgets.dart';
part 'src/services/token_service.dart';
part 'src/models/screen_share_models.dart';
part 'src/utils/screen_share_utils.dart';

const _tokenEndpoint = String.fromEnvironment(
  'TOKEN_ENDPOINT',
  defaultValue: 'http://localhost:3000/token',
);
const _maxScreens = 12;
const _moderationTopic = 'moderation';
const _codeLength = 6;
const _pinLength = 4;
const _receiverJoinRetryWindow = Duration(seconds: 15);
const _receiverJoinRetryDelay = Duration(milliseconds: 750);
const _codeAlphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
final _codePattern = RegExp(r'^[2-9A-HJ-KM-NP-Z]{6}$');

void runMultiScreenShareApp() {
  if (kIsWeb) {
    usePathUrlStrategy();
  }
  runApp(const MultiScreenShareApp());
}

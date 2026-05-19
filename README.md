# mss_package

Reusable Flutter package for the Mago multi-screen share receiver and client UI.

This package intentionally excludes the server endpoint implementations from the
source app. Host applications must provide compatible token and moderation
endpoints and pass the token endpoint with `--dart-define=TOKEN_ENDPOINT=...`.

## Usage

```yaml
dependencies:
  mss_package:
    path: ../mss_package
```

```dart
import 'package:mss_package/mss_package.dart';

void main() => runMultiScreenShareApp();
```

The package includes reusable pages, widgets, models, and the HTTP client needed
to talk to your own endpoint implementation.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/models_dev_catalog_service.dart';

void main() {
  test('matching 10000 unknown models against a full catalog is fast', () {
    final catalog = ModelsDevCatalogService.parseCatalog(
      jsonEncode({
        for (var p = 0; p < 150; p++)
          'provider$p': {
            'id': 'provider$p',
            'name': 'Provider $p',
            'models': {
              for (var m = 0; m < 30; m++) 'known-$p-$m': {'name': 'K $p $m'},
            },
          },
      }),
    );
    final watch = Stopwatch()..start();
    for (var i = 0; i < 10000; i++) {
      ModelsDevCatalogService.matchModelMetadata(
        catalog: catalog,
        modelId: 'vendor/Model-$i-preview',
      );
    }
    // ignore: avoid_print
    print('TIMING match 10000: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    expect(
      ModelsDevCatalogService.matchModelMetadata(
        catalog: catalog,
        modelId: 'vendor/known-7-3',
      )?.provider.id,
      'provider7',
    );
  });
}

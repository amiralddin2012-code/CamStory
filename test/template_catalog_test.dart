import 'package:flutter_test/flutter_test.dart';
import 'package:camstory/core/templates/capture_template.dart';

void main() {
  test('catalog contains ten curated templates', () {
    expect(TemplateCatalog.values, hasLength(10));
  });

  test('saved template identifiers resolve safely', () {
    expect(TemplateCatalog.byId('birthday').id, 'birthday');
    expect(TemplateCatalog.byId('missing').id, 'clean');
  });

  test('template identifiers are unique', () {
    final ids = TemplateCatalog.values.map((template) => template.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('clean template does not draw a frame', () {
    expect(TemplateCatalog.clean.showFrame, isFalse);
  });

  test('decorative templates have visible headline and caption', () {
    for (final template in TemplateCatalog.values.where((t) => t.showFrame)) {
      expect(template.headline, isNotEmpty);
      expect(template.caption, isNotEmpty);
    }
  });
}

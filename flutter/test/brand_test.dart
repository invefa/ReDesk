import 'package:flutter_hbb/common/brand.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('brand text replaces the product name and keeps URLs intact', () {
    expect(kAppName, 'ReDesk');
    expect(kAppDeveloper, 'invefa');
    expect(kUseOfficialUpdateChannel, isFalse);
    expect(brandText('About RustDesk'), 'About ReDesk');
    expect(brandText('Show RustDesk'), 'Show ReDesk');
    expect(
      brandText('RustDesk https://rustdesk.com/docs'),
      'ReDesk https://rustdesk.com/docs',
    );
    expect(brandText('https://github.com/rustdesk/rustdesk'),
        'https://github.com/rustdesk/rustdesk');
  });
}

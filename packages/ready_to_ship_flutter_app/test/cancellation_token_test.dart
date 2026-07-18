import 'package:ready_to_ship_flutter_app/ready_to_ship_flutter_app.dart';
import 'package:test/test.dart';

void main() {
  test('cancellation is observable and idempotent', () async {
    final token = CancellationToken();
    expect(token.isCancelled, isFalse);

    token.cancel();
    token.cancel();

    await token.whenCancelled;
    expect(token.isCancelled, isTrue);
  });
}

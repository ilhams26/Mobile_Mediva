import 'package:flutter_test/flutter_test.dart';
import 'package:mediva/screens/midtrans_screen.dart';

void main() {
  group('MidtransPaymentScreen.parsePaymentCallbackResult', () {
    test('ignores Midtrans own checkout and redirection URLs', () {
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://app.sandbox.midtrans.com/snap/v4/redirection/abc-token',
        ),
        isNull,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://app.sandbox.midtrans.com/snap/v2/vtweb/abc-token#/finish',
        ),
        isNull,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://api.sandbox.veritrans.co.id/v2/token/rba/callback',
        ),
        isNull,
      );
    });

    test('detects Mediva /payment/finish and /payment/error routes', () {
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://kelompok9.my.id/payment/finish?order_id=ORD-20261221-001&status_code=200&transaction_status=settlement',
        ),
        isTrue,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://custom-host.test/payment/finish?order_id=ORD-1&transaction_status=capture',
          configuredHost: 'https://custom-host.test',
        ),
        isTrue,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'https://kelompok9.my.id/payment/error?order_id=ORD-20261221-001&transaction_status=cancel',
        ),
        isFalse,
      );
    });

    test('intercepts legacy Midtrans Sandbox default example.com redirect with query params', () {
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'http://example.com/?order_id=ORD-20261221-001&status_code=200&transaction_status=settlement',
        ),
        isTrue,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'http://example.com/?order_id=ORD-20261221-001&transaction_status=expire',
        ),
        isFalse,
      );
      expect(
        MidtransPaymentScreen.parsePaymentCallbackResult(
          'http://example.com/',
        ),
        isNull,
      );
    });
  });
}

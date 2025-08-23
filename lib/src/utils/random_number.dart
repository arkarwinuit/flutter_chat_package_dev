import 'dart:math';

String generateRandomNumberString(int length) {
  final random = Random();
  String result = '';
  for (int i = 0; i < length; i++) {
    result += random.nextInt(10).toString(); // generates 0-9
  }
  return result;
}
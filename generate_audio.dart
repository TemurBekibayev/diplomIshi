import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

void main() {
  int sampleRate = 44100;
  double duration = 2.0; // 2 seconds
  int numSamples = (sampleRate * duration).toInt();
  int amplitude = 16000;

  var file = File('assets/audios/alarm.wav');
  var byteData = ByteData(44 + numSamples * 2);

  // RIFF header
  byteData.setUint8(0, 0x52); // 'R'
  byteData.setUint8(1, 0x49); // 'I'
  byteData.setUint8(2, 0x46); // 'F'
  byteData.setUint8(3, 0x46); // 'F'
  byteData.setUint32(4, 36 + numSamples * 2, Endian.little);
  byteData.setUint8(8, 0x57);  // 'W'
  byteData.setUint8(9, 0x41);  // 'A'
  byteData.setUint8(10, 0x56); // 'V'
  byteData.setUint8(11, 0x45); // 'E'

  // fmt chunk
  byteData.setUint8(12, 0x66); // 'f'
  byteData.setUint8(13, 0x6D); // 'm'
  byteData.setUint8(14, 0x74); // 't'
  byteData.setUint8(15, 0x20); // ' '
  byteData.setUint32(16, 16, Endian.little); // chunk size
  byteData.setUint16(20, 1, Endian.little);  // audio format (PCM)
  byteData.setUint16(22, 1, Endian.little);  // num channels
  byteData.setUint32(24, sampleRate, Endian.little); // sample rate
  byteData.setUint32(28, sampleRate * 2, Endian.little); // byte rate
  byteData.setUint16(32, 2, Endian.little);  // block align
  byteData.setUint16(34, 16, Endian.little); // bits per sample

  // data chunk
  byteData.setUint8(36, 0x64); // 'd'
  byteData.setUint8(37, 0x61); // 'a'
  byteData.setUint8(38, 0x74); // 't'
  byteData.setUint8(39, 0x61); // 'a'
  byteData.setUint32(40, numSamples * 2, Endian.little);

  // audio data
  for (int i = 0; i < numSamples; i++) {
    double t = i / sampleRate;
    double freq = 600 + 400 * sin(2 * pi * 3 * t);
    int val = (amplitude * sin(2 * pi * freq * t)).toInt();
    byteData.setInt16(44 + i * 2, val, Endian.little);
  }

  file.writeAsBytesSync(byteData.buffer.asUint8List());
  print('alarm.wav created.');
}

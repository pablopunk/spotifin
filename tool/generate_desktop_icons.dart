import 'dart:io';

import 'package:image/image.dart' as image;

void main() {
  final source = image.decodePng(
    File('assets/branding/app_icon.png').readAsBytesSync(),
  );
  if (source == null) {
    throw StateError('assets/branding/app_icon.png is not a valid PNG');
  }

  image.Image resize(int size) => image.copyResize(
    source,
    width: size,
    height: size,
    interpolation: image.Interpolation.average,
  );

  final linuxIcon = File('linux/icons/spotifin.png');
  linuxIcon.parent.createSync(recursive: true);
  linuxIcon.writeAsBytesSync(image.encodePng(resize(512)));

  final windowsIcons = [
    for (final size in [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]) resize(size),
  ];
  File('windows/runner/resources/app_icon.ico')
      .writeAsBytesSync(image.IcoEncoder().encodeImages(windowsIcons));
}

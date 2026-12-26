import 'dart:ffi';

import 'frame_call.dart';

typedef _ApplyFrameNative = Void Function(Pointer<Double>, Int32, Int32);
typedef _ApplyFrameDart = void Function(Pointer<Double>, int, int);

/// Binds the native frame function at [address], which reads its frames from
/// the [capacity] doubles at [bufferAddress].
FrameCall? bindFrameCall({required int address, required int bufferAddress, required int capacity}) {
  final apply = Pointer<NativeFunction<_ApplyFrameNative>>.fromAddress(address)
      // Not `isLeaf`: UIKit can synchronously re-enter Dart from inside the
      // call (FlutterViewController layout → viewport metrics), which
      // deadlocks a leaf call.
      .asFunction<_ApplyFrameDart>();
  final buffer = Pointer<Double>.fromAddress(bufferAddress);
  return (buffer: buffer.asTypedList(capacity), apply: (length, pluginId) => apply(buffer, length, pluginId));
}

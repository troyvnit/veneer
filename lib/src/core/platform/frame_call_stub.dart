import 'frame_call.dart';

/// The web has no `dart:ffi`, and no native layer to call.
FrameCall? bindFrameCall({required int address, required int bufferAddress, required int capacity}) => null;

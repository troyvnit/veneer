import 'dart:typed_data';

/// The native frame function, and the buffer it reads a frame from.
typedef FrameCall = ({Float64List buffer, void Function(int length, int pluginId) apply});

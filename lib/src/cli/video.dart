import 'dart:io';

/// Turns a flow's frames/ into run.mp4 with ffmpeg, when ffmpeg is installed.
class Video {
  static Future<bool> available() async {
    try {
      return (await Process.run('ffmpeg', ['-version'])).exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> encode(Directory flowDir, {int fps = 6, bool keepFrames = false}) async {
    final frames = Directory('${flowDir.path}/frames');
    if (!frames.existsSync() || frames.listSync().isEmpty) return false;
    final r = await Process.run('ffmpeg', [
      '-y', '-loglevel', 'error',
      '-framerate', '$fps',
      '-i', '${frames.path}/f_%05d.png',
      '-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p',
      '-c:v', 'libx264', '-crf', '26', '-movflags', '+faststart',
      '${flowDir.path}/run.mp4',
    ]);
    if (r.exitCode != 0) {
      stderr.writeln('video: ffmpeg failed: ${r.stderr}');
      return false;
    }
    if (!keepFrames) frames.deleteSync(recursive: true);
    return true;
  }
}

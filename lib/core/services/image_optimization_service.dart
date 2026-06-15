import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final imageOptimizationServiceProvider = Provider<ImageOptimizationService>(
  (ref) => const ImageOptimizationService(),
);

class ImageOptimizationService {
  const ImageOptimizationService();

  static const maxDimension = 1080;
  static const targetMinBytes = 100 * 1024;
  static const targetMaxBytes = 200 * 1024;
  static const _idealBytes = 150 * 1024;
  static const _maxSides = <int>[1080, 960, 840, 720];
  static const _qualities = <int>[80, 76, 72, 68, 64, 60, 56, 52, 48, 44, 40];

  Future<File> compressImage(File originalFile) async {
    if (!await originalFile.exists()) {
      throw ArgumentError('La imagen original no existe: ${originalFile.path}');
    }

    final candidates = <File>[];
    _CompressionCandidate? bestCandidate;
    final originalSize = await _readImageSize(originalFile);

    for (final maxSide in _maxSides) {
      final targetSize = _fitWithinMaxSide(originalSize, maxSide);
      for (final quality in _qualities) {
        final targetPath = _targetPath(maxSide, quality);
        final compressed = await FlutterImageCompress.compressAndGetFile(
          originalFile.absolute.path,
          targetPath,
          minWidth: targetSize.width,
          minHeight: targetSize.height,
          quality: quality,
          format: CompressFormat.jpeg,
          keepExif: false,
          autoCorrectionAngle: true,
          numberOfRetries: 3,
        );

        if (compressed == null) {
          continue;
        }

        final file = File(compressed.path);
        if (!await file.exists()) {
          continue;
        }

        candidates.add(file);
        final candidate = _CompressionCandidate(
          file: file,
          sizeBytes: await file.length(),
        );

        if (_isInTargetRange(candidate.sizeBytes)) {
          await _deleteUnusedCandidates(candidates, keep: file);
          return file;
        }

        if (_isBetterCandidate(candidate, bestCandidate)) {
          bestCandidate = candidate;
        }
      }
    }

    if (bestCandidate == null) {
      throw StateError('No se pudo optimizar la imagen seleccionada.');
    }

    await _deleteUnusedCandidates(candidates, keep: bestCandidate.file);
    return bestCandidate.file;
  }

  static bool _isInTargetRange(int sizeBytes) {
    return sizeBytes >= targetMinBytes && sizeBytes <= targetMaxBytes;
  }

  static Future<_ImageSize> _readImageSize(File file) async {
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    try {
      return _ImageSize(width: image.width, height: image.height);
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  static _ImageSize _fitWithinMaxSide(_ImageSize originalSize, int maxSide) {
    final longestSide = originalSize.longestSide;
    if (longestSide <= maxSide) {
      return originalSize;
    }

    final scale = maxSide / longestSide;
    return _ImageSize(
      width: (originalSize.width * scale).round().clamp(1, maxSide).toInt(),
      height: (originalSize.height * scale).round().clamp(1, maxSide).toInt(),
    );
  }

  static bool _isBetterCandidate(
    _CompressionCandidate candidate,
    _CompressionCandidate? currentBest,
  ) {
    if (currentBest == null) {
      return true;
    }

    final candidateFits = candidate.sizeBytes <= targetMaxBytes;
    final currentFits = currentBest.sizeBytes <= targetMaxBytes;
    if (candidateFits != currentFits) {
      return candidateFits;
    }

    if (candidateFits) {
      final candidateDistance = (candidate.sizeBytes - _idealBytes).abs();
      final currentDistance = (currentBest.sizeBytes - _idealBytes).abs();
      return candidateDistance < currentDistance;
    }

    return candidate.sizeBytes < currentBest.sizeBytes;
  }

  static String _targetPath(int dimension, int quality) {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    return '${Directory.systemTemp.path}/om_image_${stamp}_${dimension}_q$quality.jpg';
  }

  static Future<void> _deleteUnusedCandidates(
    List<File> candidates, {
    required File keep,
  }) async {
    for (final candidate in candidates) {
      if (candidate.path == keep.path) {
        continue;
      }

      try {
        if (await candidate.exists()) {
          await candidate.delete();
        }
      } catch (_) {}
    }
  }
}

class _CompressionCandidate {
  const _CompressionCandidate({
    required this.file,
    required this.sizeBytes,
  });

  final File file;
  final int sizeBytes;
}

class _ImageSize {
  const _ImageSize({
    required this.width,
    required this.height,
  });

  final int width;
  final int height;

  int get longestSide => width > height ? width : height;
}

import 'package:equatable/equatable.dart';

class LastFmSettings extends Equatable {
  const LastFmSettings({
    required this.listeningUsername,
    required this.selfUsername,
  });

  static const empty = LastFmSettings(
    listeningUsername: '',
    selfUsername: '',
  );

  final String listeningUsername;
  final String selfUsername;

  bool get hasListeningUsername => listeningUsername.trim().isNotEmpty;

  bool get hasSelfUsername => selfUsername.trim().isNotEmpty;

  LastFmSettings normalized() {
    return LastFmSettings(
      listeningUsername: listeningUsername.trim(),
      selfUsername: selfUsername.trim(),
    );
  }

  LastFmSettings copyWith({
    String? listeningUsername,
    String? selfUsername,
  }) {
    return LastFmSettings(
      listeningUsername: listeningUsername ?? this.listeningUsername,
      selfUsername: selfUsername ?? this.selfUsername,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        listeningUsername,
        selfUsername,
      ];
}

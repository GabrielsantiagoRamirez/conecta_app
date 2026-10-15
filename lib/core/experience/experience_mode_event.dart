import 'experience_mode.dart';

sealed class ExperienceModeEvent {
  const ExperienceModeEvent();
}

final class ExperienceModeRestore extends ExperienceModeEvent {
  const ExperienceModeRestore();
}

final class ExperienceModeRequireSelection extends ExperienceModeEvent {
  const ExperienceModeRequireSelection();
}

final class ExperienceModeApplyLocalTimeSuggestion extends ExperienceModeEvent {
  const ExperienceModeApplyLocalTimeSuggestion();
}

final class ExperienceModeToggleMode extends ExperienceModeEvent {
  const ExperienceModeToggleMode();
}

final class ExperienceModeSetMode extends ExperienceModeEvent {
  const ExperienceModeSetMode(this.mode);

  final ExperienceMode mode;
}

final class ExperienceModePreviewMode extends ExperienceModeEvent {
  const ExperienceModePreviewMode(this.mode);

  final ExperienceMode mode;
}

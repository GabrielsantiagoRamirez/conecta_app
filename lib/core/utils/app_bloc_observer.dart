import 'package:flutter_bloc/flutter_bloc.dart';

import '../crash/global_error_hooks.dart';

class AppBlocObserver extends BlocObserver {
  @override
  void onChange(BlocBase bloc, Change change) {
    super.onChange(bloc, change);
  }

  @override
  void onTransition(Bloc bloc, Transition transition) {
    super.onTransition(bloc, transition);
  }

  @override
  void onError(BlocBase bloc, Object error, StackTrace stackTrace) {
    recordCaughtError(error, stackTrace);
    super.onError(bloc, error, stackTrace);
  }
}
